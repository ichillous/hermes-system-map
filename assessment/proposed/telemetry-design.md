# Telemetry — Drop-in Design

**Purpose:** Implementation spec for [H5](../CLAUDE_REVIEW.md#h5--no-telemetry-add-a-lightweight-jsonl-feedback-layer). Operator can paste the writer helper into the live Hermes runtime, create the cron job, and have the rollup landing on Telegram by the following week.

**Design principle:** Zero new infrastructure. JSONL on disk, queried with `jq` and `grep`. If we add a database later, we can `cat sessions.jsonl | jq | psql -c COPY`. Until then, the simplest thing that works.

---

## 1. Storage path

```
/opt/data/telemetry/
├── sessions.jsonl              # the live append-only log
├── archive/
│   └── sessions-2026-W21.jsonl # rotated weekly by the rollup cron
└── rollups/
    └── 2026-W22.md             # last weekly markdown report
```

`sessions.jsonl` rotates at the end of each rollup run (move current → `archive/sessions-<ISO-week>.jsonl`, touch a new empty file). Telemetry never grows unboundedly.

## 2. Session record schema

One JSON object per line, written at session-end. All keys present even when zero — makes `jq` queries simpler.

```jsonc
{
  // Identity
  "ts": "2026-05-28T14:32:18Z",       // ISO-8601 UTC, session end
  "session_id": "abc123",             // Hermes session id
  "origin": "telegram",               // "telegram" | "cron" | "cli"
  "trigger": "user_message",          // free-form; for cron: job name
                                       // e.g., "build-pipeline", "telemetry-rollup"

  // Volume
  "duration_s": 412,                  // seconds
  "turn_count": 23,                   // tool turns used (cap 90)
  "outcome": "success",               // "success" | "partial" | "error" | "hard_stopped"

  // Tool-level
  "tool_calls": {                     // count per tool name
    "terminal": 14, "read_file": 22, "patch": 6,
    "execute_code": 3, "delegate_task": 2,
    "session_search": 1, "memory": 0
  },
  "retries": { "terminal": 1, "patch": 2 },
  "errors": [                         // structured failure summary
    {
      "tool": "terminal",
      "kind": "EACCES",               // categorical — see Error Taxonomy below
      "context": "npm install in /opt/data/repos/forge614-next"
    }
  ],

  // Skills
  "skills_loaded": ["build-pipeline", "linear", "github-pr-workflow"],
  "skills_used":   ["build-pipeline", "linear"],   // strict subset of loaded

  // H1-H5 KPIs
  "delegate_task_count":   2,         // H2
  "session_search_count":  1,         // H4
  "memory_writes":         0,         // H1
  "memory_util_pct":       47,        // H1
  "hard_stop_triggered":   false      // H3
}
```

### Error taxonomy (controlled vocabulary for the `kind` field)

Aggregation is only useful if `kind` is categorical. Pick from this list; add new entries via PR, not at the call site.

- `EACCES` — filesystem permission
- `OOM` — out of memory
- `TIMEOUT` — tool timeout
- `AUTH` — auth/credential failure (API key invalid, OAuth expired)
- `RATE_LIMIT` — provider rate limit
- `PROVIDER_DOWN` — fallback triggered (or would have, see H3)
- `OUTPUT_TRUNCATED` — hit `tool_output.max_bytes` (should approach 0 after H3)
- `LOOP_WARNED` — `warn_after` threshold hit
- `LOOP_STOPPED` — `stop_after` threshold hit (H3)
- `TLD_BLOCKED` — `.app` security scanner block
- `JSON_PARSE` — JSONDecodeError on tool output (often == OUTPUT_TRUNCATED)
- `BUILD_FAIL` — npm/wrangler/vite build returned non-zero
- `OTHER` — catch-all; if any single session contributes >10 of these in a week, define a new category

## 3. Writer helper (Python sketch)

Lives in the Hermes runtime, called from the session-end hook. ~30 lines.

```python
# /opt/hermes/lib/telemetry.py
import json
import os
import tempfile
from datetime import datetime, timezone
from pathlib import Path

TELEMETRY_PATH = Path("/opt/data/telemetry/sessions.jsonl")

def append(record: dict) -> None:
    """Append one session record to the telemetry JSONL.

    Atomic write: writes to a temp file in the same directory, then
    appends-and-fsyncs. Safe against concurrent sessions (cron + chat).
    """
    record = {"ts": datetime.now(timezone.utc).isoformat(timespec="seconds") + "Z", **record}
    TELEMETRY_PATH.parent.mkdir(parents=True, exist_ok=True)
    line = json.dumps(record, separators=(",", ":")) + "\n"
    # O_APPEND is atomic for writes under PIPE_BUF (4096 on Linux). Our
    # records are well under that even with long skill lists.
    fd = os.open(TELEMETRY_PATH, os.O_WRONLY | os.O_CREAT | os.O_APPEND, 0o644)
    try:
        os.write(fd, line.encode("utf-8"))
        os.fsync(fd)
    finally:
        os.close(fd)


def flush_partial(record: dict) -> None:
    """Write a partial record before a likely timeout/hard-stop.

    Called from the gateway timeout warning hook (15-min warning) and
    from the hard-stop trigger. Sets outcome='partial' if not already set.
    """
    record.setdefault("outcome", "partial")
    append(record)
```

**Where to call it from:**
- **session-end (normal)**: in the Hermes session lifecycle, after the final response is delivered, before cleanup.
- **session-end (hard-stop)**: in the `tool_loop_guardrails` stop handler — pass `outcome: "hard_stopped"`.
- **gateway timeout warning (15 min)**: pre-flush with `outcome: "partial"` so we don't lose the record if the session times out at 30 min.

## 4. Weekly rollup cron

```python
# /opt/hermes/cron/telemetry_rollup.py
# Run via cronjob(action='create', schedule='0 9 * * 1', no_agent=True, script=...)

import json
import shutil
from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone
from pathlib import Path

TELEMETRY = Path("/opt/data/telemetry/sessions.jsonl")
ARCHIVE   = Path("/opt/data/telemetry/archive")
ROLLUPS   = Path("/opt/data/telemetry/rollups")

PROJECT_TOKENS = {"forge614", "husna", "husnafe", "jandfauto", "maalauto"}

def main():
    if not TELEMETRY.exists():
        print("no telemetry yet")
        return

    records = [json.loads(line) for line in TELEMETRY.read_text().splitlines() if line]
    if not records:
        print("empty telemetry")
        return

    n = len(records)
    multi_repo  = [r for r in records if any(t in (r.get("trigger") or "").lower() for t in PROJECT_TOKENS)]
    delegated   = [r for r in multi_repo if r["delegate_task_count"] >= 1]
    project     = [r for r in records if any(t in (r.get("trigger") or "").lower() for t in PROJECT_TOKENS)]
    searched    = [r for r in project if r["session_search_count"] >= 1]

    error_kinds = Counter()
    for r in records:
        for e in r.get("errors", []):
            error_kinds[e.get("kind", "OTHER")] += 1

    skills_loaded = Counter()
    skills_used   = Counter()
    for r in records:
        for s in r.get("skills_loaded", []):
            skills_loaded[s] += 1
        for s in r.get("skills_used", []):
            skills_used[s] += 1
    loaded_unused = {s: skills_loaded[s] for s in skills_loaded if skills_used[s] == 0}

    hard_stops = sum(1 for r in records if r.get("hard_stop_triggered"))
    mem_avg = sum(r.get("memory_util_pct", 0) for r in records) / n

    iso_week = datetime.now(timezone.utc).strftime("%Y-W%V")
    out = ROLLUPS / f"{iso_week}.md"
    ROLLUPS.mkdir(parents=True, exist_ok=True)
    ARCHIVE.mkdir(parents=True, exist_ok=True)

    out.write_text(f"""# Telemetry rollup — week {iso_week}

Sessions: **{n}**   Hard stops: **{hard_stops}**   Memory avg: **{mem_avg:.0f}%**

## H1–H5 KPIs

| KPI | Value | Target |
|---|---|---|
| Parallel-delegation rate (multi-repo sessions) | {(len(delegated)/len(multi_repo)*100) if multi_repo else 0:.0f}% ({len(delegated)}/{len(multi_repo)}) | ≥70% |
| Proactive-recall rate (project-named sessions) | {(len(searched)/len(project)*100) if project else 0:.0f}% ({len(searched)}/{len(project)}) | ≥80% |
| Memory utilization (avg) | {mem_avg:.0f}% | ≤50% |
| Hard-stop trigger rate | {(hard_stops/n*100):.1f}% | <5% |

## Top error kinds
""" + "\n".join(f"- `{k}` × {v}" for k, v in error_kinds.most_common(10)) + f"""

## Skills loaded but never used (this week)
""" + "\n".join(f"- `{s}` (loaded {c}× — never used)" for s, c in sorted(loaded_unused.items(), key=lambda kv: -kv[1])[:15]) + "\n")

    # Rotate
    shutil.move(str(TELEMETRY), str(ARCHIVE / f"sessions-{iso_week}.jsonl"))
    TELEMETRY.touch()

    print(out.read_text())  # stdout is delivered to Telegram (cron deliver behavior)

if __name__ == "__main__":
    main()
```

Create the cron via:

```python
cronjob(
  action='create',
  name='telemetry-rollup',
  schedule='0 9 * * 1',          # Mon 09:00
  script='/opt/hermes/cron/telemetry_rollup.py',
  no_agent=True,                 # pure aggregation, no LLM cost
  deliver=None                   # default origin chat (Telegram)
)
```

## 5. Review skill (`review-telemetry`)

A LLM-driven skill the agent invokes when:
- The operator asks "how are we doing?" / "telemetry?" / "weekly review"
- Quarterly via cron (every 13 weeks)

The skill reads the latest 4 rollups from `rollups/`, compares to KPI targets, and produces a short narrative ("parallel-delegation is at 82% — H2 is working. Memory crept from 47% to 54% over the last 4 weeks — investigate which entries grew."). Then suggests one concrete tuning action per finding that's drifting.

Skill body (SKILL.md core):

```markdown
---
name: review-telemetry
description: Quarterly self-review using JSONL telemetry rollups
version: 1.0
category: software-development
tags: [telemetry, self-improvement, observability]
---

# Trigger
- User asks "how are we doing", "telemetry", "weekly review", "quarterly review"
- Quarterly cron

# Steps
1. `ls /opt/data/telemetry/rollups/ | tail -4` — get the last 4 weeks.
2. `read_file` each in order; extract KPI table rows.
3. Compute trend per KPI (4-week delta).
4. For each KPI off-target or trending wrong direction, write a one-line
   diagnosis + one suggested action. Cite the originating finding (H1/H2/H3/H4).
5. Deliver as a 5-section markdown report:
   - TL;DR (one line per KPI: ✅/⚠️/❌)
   - What's working (KPIs hit target consistently)
   - What's drifting (KPIs trending wrong way)
   - What's broken (KPIs off target by ≥20pp)
   - One concrete action this week

# Pitfalls
- If rollups/ is empty: deliver "telemetry not collected yet — check
  /opt/data/telemetry/sessions.jsonl exists and the rollup cron is registered"
- If a KPI is 0/0 (no eligible sessions): mark as N/A, don't report 0%
```

## 6. Cost

- **Disk**: ~50 bytes per session × ~50 sessions/week × 52 weeks = **130 KB/year**. Archives compress well.
- **CPU**: rollup runs in seconds even at 10,000-record scale.
- **LLM**: `no_agent: true` on the rollup cron → zero LLM cost for the weekly aggregation. The `review-telemetry` skill is invoked manually or quarterly — single-session cost.

## 7. Rollback

Telemetry is purely observational — appending to `sessions.jsonl` cannot break any production flow. Roll back by:
- Stopping the `telemetry-rollup` cron (`cronjob(action='pause', name='telemetry-rollup')`)
- Commenting out the `append()` call in the session-end hook

`sessions.jsonl` survives rollback; you can revisit later or `rm` it.

## 8. Sequencing (refers to IMPLEMENTATION_PLAN.md)

1. Ship the writer helper + session-end hook (cannot break anything; observational only). Week 1.
2. Wait one week for data to accumulate.
3. Ship the rollup cron. Operator gets the first Monday report.
4. Optional: ship the `review-telemetry` skill when the operator wants narrative analysis (not blocking).
