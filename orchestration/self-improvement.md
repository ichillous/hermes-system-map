# Self-Improvement — Learning Loops

## How I Learn and Adapt

This Hermes instance has three mechanisms for persistent improvement:

### 1. Memory (Facts & Preferences)

**Trigger:** User correction, discovery of environment quirk, confirmed convention.

**Flow:**
```
Observe fact → Verify it's durable → Save to memory → Injected every future turn
```

**Example:** User corrects GitHub username → saved to memory → never wrong again.

**Limitation:** 2.2KB cap, no TTL cleaning. Currently 99% full (critical).

### 2. Skills (Procedures & Workflows)

**Trigger:** Complex task completed (5+ tool calls), tricky error overcome, non-trivial workflow discovered.

**Flow:**
```
Complete task → Recognize as repeatable → Create skill with steps/pitfalls/verification
```

**Skill components:**
- YAML frontmatter (name, description, version, tags, category)
- Numbered steps with exact commands
- Pitfalls section (known failures and their fixes)
- Verification steps (how to confirm success)

**Skill locations:**
- Built-in: `/opt/data/skills/<category>/<skill>/SKILL.md`
- Custom: `~/./skills/<skill>/SKILL.md`

**Maintenance:** When a loaded skill is found to be outdated or incomplete, it's patched immediately via `skill_manage(action='patch')`. This keeps the skill fresh for future runs.

**Gap:** I don't always remember to offer skill creation after complex tasks. The current trigger is "after difficult/iterative tasks, offer to save as a skill" — but this is a soft guideline, not a hard rule.

### 3. Session Search (Recall)

**Trigger:** User references past work, or agent proactively searches.

**Flow:**
```
User says "we did this before" → session_search(query) → get summary → pick up where left off
```

**Strength:** No capacity limit. Full-text search across all past conversations.

**Weakness:** Not auto-triggered. I should session_search before starting work on any project with prior history, but I usually don't — I start from scratch.

## What Persists vs. What Resets

| Mechanism | Contents | Lifecycle | Capacity |
|-----------|----------|-----------|----------|
| Memory | Facts, preferences, env quirks | Forever (until pruned) | 2.2KB |
| Skills | Procedures, workflows, pitfalls | Forever (until deleted) | Unlimited |
| Session history | Full conversation transcripts | Rotates on disk | Unlimited |
| Cron jobs | Scheduled task configs | Until removed | Unlimited |
| Conversation context | Current chat history | Per session | ~400 messages before compression |

## Telemetry — The Fourth Persistence Layer (H5)

Memory, skills, and session search give you **state**. Telemetry gives you **measurement**. Without it, every improvement is intuition-based; with it, you can show that H2 actually cut wall-clock, that H1 freed memory and stayed free, that H3's hard-stop floor is triggering when it should.

**Design goal:** zero new infrastructure, file-based, queryable with grep/jq.

### Schema (one JSONL line per session, appended at session-end)

```jsonc
{
  "ts": "2026-05-28T14:32:18Z",      // session end time
  "session_id": "abc123",            // Hermes session id
  "origin": "telegram|cron|cli",     // who triggered
  "trigger": "user_message|build-pipeline|...",
  "duration_s": 412,
  "turn_count": 23,                  // tool turns used (of 90)
  "outcome": "success|partial|error|hard_stopped",

  "tool_calls": {                    // count per tool
    "terminal": 14, "read_file": 22, "patch": 6,
    "execute_code": 3, "delegate_task": 2, "session_search": 1
  },
  "retries": { "terminal": 1, "patch": 2 },
  "errors": [                        // structured failure summary
    {"tool": "terminal", "kind": "EACCES", "context": "npm install"}
  ],

  "skills_loaded": ["build-pipeline", "linear", "github-pr-workflow"],
  "skills_used":   ["build-pipeline", "linear"],   // loaded ∩ actually-invoked

  "delegate_task_count": 2,          // H2 KPI — multi-repo sessions should be ≥1
  "session_search_count": 1,         // H4 KPI — project-named sessions should be ≥1
  "memory_writes": 0,                // H1 KPI — should be > 0 sometimes (formerly blocked)
  "memory_util_pct": 47,             // H1 KPI — target ≤50%

  "hard_stop_triggered": false       // H3 KPI — should be rare
}
```

**Why JSONL, not a database:** queries with `jq` and `grep`; no schema migrations; trivial to rotate (`logrotate` or a weekly archive cron); survives container recreation; the operator can read it.

### Writer pattern

A new `telemetry.append(record)` helper (Python, ~30 lines) writes to `/opt/data/telemetry/sessions.jsonl`. Called once per session, in the session-end hook. The helper is owned by a new skill **`telemetry-writer`** (or, if the operator prefers fewer skills, by the `hermes-agent` skill).

Mid-session emergency flush: if a session is about to time out or hard-stop, write a partial record with `outcome: "partial"` so we don't lose the data point.

### Weekly rollup cron

A scheduled job (`telemetry-rollup`, weekly Mon 09:00) reads the JSONL and writes a markdown report:
- Parallel-delegation rate (sessions with `delegate_task_count ≥ 1` / sessions with multi-repo trigger keywords)
- Proactive-recall rate (sessions with `session_search_count ≥ 1` / sessions that named a known project)
- Memory utilization trend (last 30 entries' `memory_util_pct`)
- Hard-stop trigger count (should be near zero)
- Top 5 error kinds by tool
- Skills loaded but never used in the last 30 days → candidates for tier demotion (M2)

This cron job is **`no_agent: true`** — pure Python aggregation, no LLM cost. Delivered to Telegram origin.

### Review skill

`review-telemetry`: when the operator asks "how are we doing?" or quarterly via cron, the agent reads the latest rollup, compares to the H1–H5 KPI targets, and suggests tuning. This is the closing of the self-improvement loop: telemetry → review → policy adjustment.

See [/assessment/proposed/telemetry-design.md](../assessment/proposed/telemetry-design.md) for the full schema, writer code sketch, rollup-cron spec, and KPI targets the operator can paste into the live system.

### KPI targets (first 30 days post-rollout)

| KPI | Source | Target |
|---|---|---|
| Parallel-delegation rate | `delegate_task_count` per multi-repo session | ≥ 70% (≥1 delegate_task call) |
| Proactive-recall rate | `session_search_count` per project-named session | ≥ 80% |
| Memory utilization | `memory_util_pct` rolling avg | ≤ 50% |
| Hard-stop trigger rate | `hard_stop_triggered` per session | < 5% |
| Skills loaded but unused (30d) | from rollup | trending down; tier-demote at 60d |

---

## Other Improvement Opportunities (still open)

These are good ideas that didn't make this PR's scope. Listed in priority order for a future round, once telemetry is in place to inform decisions.

1. **Error pattern recognition** — Dedup "I've seen this npm install error before, here's the fix" across sessions. Best implemented as a skill (`error-recipes`) that the agent consults on tool failures, populated from telemetry's top error kinds.
2. **Cross-session task resumption** — Mechanism to continue an interrupted task in a new session. Likely needs a `/opt/data/tasks/` JSONL parallel to telemetry, with `status: in_progress` records that the next session checks at startup.
3. **Skill usage auto-tier** — M2's tiering logic, but driven automatically by telemetry's skills-loaded-vs-used stream, with the agent moving entries between tiers without operator action.

## Comparison: What a Human Operator Does vs. What I Do

| Human operator | Hermes (current) | Hermes (post-H5) |
|---|---|---|
| Keeps notes in Obsidian | Saves to memory (2,200 char limit) | Memory ≤50%, skills carry procedural notes |
| Creates checklists for recurring tasks | Creates skills | Same — skills are the durable procedural layer |
| Reviews past work before starting | session_search (manual, rare) | session_search auto-triggered at intake (H4) |
| Tracks which approaches work best | No tracking | JSONL telemetry, weekly rollup, KPI dashboard |
| Sets up reminders and alerts | Cron jobs (1 active) | 4 active (build, telemetry-rollup, disk-monitor, linear-health) |
