# Scheduling — Cron Jobs & Recurring Tasks

## Architecture

```
hermes cron              ← CLI command that starts the scheduler daemon
   │
   ├── cron job A   ─── schedule: every 1h ─── skills: [build-pipeline]
   ├── cron job B   ─── schedule: 0 9 * * * ─── script: health-check.sh
   └── cron job C   ─── schedule: every 30m ─── no_agent: true (script-only)
```

**Scheduler behavior:**
- Reads jobs from internal state (not from file system)
- Each tick spawns a **fresh agent session** — no conversation history
- Jobs deliver results to configured target (origin chat, local file, all channels)
- Jobs can be chained via `context_from` — job B receives job A's last output

## Current Active Jobs

### 1. Build Pipeline (`build-pipeline`)
- **Schedule**: Every ~1 hour
- **Skills**: `build-pipeline` (devops)
- **Workdir**: None (scheduler default)
- **Deliver**: Origin chat (Telegram DM)
- **Description**: Queries Linear for open P0/P1 issues in FORG (Forge614) and HUS (Husna) teams. Evaluates code-actionability, delegates fixes to subagents, commits, pushes, and updates Linear status.
- **Model**: Pinned at creation time (not shared in this doc)

### Currently Running Jobs: 1

## Job Storage & Lifecycle

Jobs are created/managed via the `cronjob` tool:
- `action='create'` — schedule a new job with prompt, skills, schedule
- `action='list'` — inspect all jobs
- `action='update'` — change schedule, prompt, skills, model
- `action='pause'` / `action='resume'` — suspend/resume without deleting
- `action='remove'` — delete a job (must list first to get job_id)
- `action='run'` — trigger immediate one-time execution

**Important:** Never guess job IDs — always `list` first.

## Job Configuration Options

| Parameter | Purpose | Example |
|-----------|---------|---------|
| `schedule` | Frequency or cron expression | `'30m'`, `'every 2h'`, `'0 9 * * *'` |
| `prompt` | Self-contained task instructions | `'Scan Linear for open P0 issues...'` |
| `skills` | Skills to load at runtime | `['build-pipeline']` |
| `deliver` | Where to send output | Omit for origin chat, `'local'` for file only |
| `model` | Per-job model override | `{provider: 'anthropic', model: 'claude-sonnet-4'}` |
| `script` | Bash/Python script for bare execution | Path to executable script |
| `no_agent` | Skip LLM, deliver script stdout verbatim | `true` (watchdog pattern) |
| `context_from` | Chain job outputs | `['job_id_A']` |
| `enabled_toolsets` | Restrict available tools (saves tokens) | `['terminal', 'file']` |
| `workdir` | Working directory (loads AGENTS.md) | `/opt/data/repos/forge614-next` |

## Script-Only (Watchdog) Mode

For recurring tasks that don't need an LLM, use `no_agent=true`:
- Scheduler runs the script on schedule
- If stdout is non-empty → delivered verbatim (silent alert for no-change)
- If stdout is empty → silent (nothing to report)
- If exit non-zero → error alert sent

**Use cases:** Disk usage monitoring, deploy health checks, CI status polling, heartbeat pings.

## Proposed Cron Jobs (M4 — specified, not just suggested)

These three additions have the highest yield-per-minute-of-setup. Each is spec'd here so the operator can paste-and-go.

### Job 2 — `telemetry-rollup` (weekly, Mon 09:00 UTC)

```python
cronjob(
  action='create',
  name='telemetry-rollup',
  schedule='0 9 * * 1',
  script='/opt/hermes/cron/telemetry_rollup.py',
  no_agent=True,          # pure aggregation; saves LLM cost
  deliver=None,           # default: origin chat (Telegram)
)
```

- **What it does:** reads `/opt/data/telemetry/sessions.jsonl`, computes the H1–H5 KPIs (parallel rate, recall rate, memory util, hard-stop rate, top error kinds, loaded-but-unused skills), writes `/opt/data/telemetry/rollups/<ISO-week>.md`, rotates the live JSONL to `archive/`, prints the markdown to stdout (the cron deliver hook ships it to Telegram).
- **Implementation:** full Python in [/assessment/proposed/telemetry-design.md](../assessment/proposed/telemetry-design.md) §4.
- **Depends on:** H5 telemetry writer being live ≥7 days.
- **Failure mode:** if telemetry not yet collecting, the script prints "no telemetry yet" and exits 0 — silent, no spurious alerts.

### Job 3 — `disk-memory-monitor` (every 30 min, watchdog)

```python
cronjob(
  action='create',
  name='disk-memory-monitor',
  schedule='*/30 * * * *',
  script='/opt/hermes/cron/disk_memory_monitor.sh',
  no_agent=True,           # watchdog pattern: stdout empty = OK
)
```

Script body:

```bash
#!/usr/bin/env bash
# /opt/hermes/cron/disk_memory_monitor.sh
# Emits an alert ONLY if disk >80% or memory >80%. Otherwise silent.

set -euo pipefail

disk_pct=$(df --output=pcent /opt/data | tail -1 | tr -d ' %')
mem_pct=$(free | awk '/^Mem:/ { printf("%.0f\n", $3/$2*100) }')

alert=""
if (( disk_pct > 80 )); then
  alert+="DISK: /opt/data at ${disk_pct}% (>80%)\n"
fi
if (( mem_pct > 80 )); then
  alert+="MEM: ${mem_pct}% (>80%)\n"
fi

if [[ -n "$alert" ]]; then
  printf "⚠️ Hermes container resource alert\n\n%b" "$alert"
fi
```

- **Why this matters:** OpenNext builds use ~3–4 GB out of the container's 5 GB; bottlenecks.md shows npm/Next.js build success rates at 70%/60%. Many "build failures" are actually OOM. This catches the OOM-soon condition before it crashes a build.
- **Cost:** zero LLM tokens (watchdog mode). Two shell commands every 30 min.
- **Tuning:** thresholds at 80%; bump to 85% if alerts become noisy, or 75% if you want earlier warning.

### Job 4 — `linear-sprint-health` (daily, 08:30 UTC, LLM-driven)

```python
cronjob(
  action='create',
  name='linear-sprint-health',
  schedule='30 8 * * *',
  skills=['linear'],
  prompt='''Query Linear for teams FORG (Forge614) and HUS (Husna).
For each team, report:
  - Open P0 count and titles
  - Open P1 count
  - In-progress count (any priority)
  - Blocked-issue count and titles
  - Oldest open issue (title + days-since-creation)

Deliver as one Telegram message. Be terse: bullets, no preamble.
If no P0/blockers in either team, lead with "✅ No P0 or blockers."

Pitfalls (apply M3 workarounds):
  - Linear API on .app TLD: use execute_code() + urllib.request,
    not terminal('curl').
  - LINEAR_API_KEY is in .env; if execute_code can't see it,
    terminal('printenv LINEAR_API_KEY') first.
  - Long descriptions trip the (now 200KB) max_bytes cap — omit
    descriptions from the collection query.
''',
  deliver=None,           # default: Telegram
)
```

- **Why this matters:** the operator currently checks Linear by hand. A daily summary at 08:30 is a 30-second read that surfaces blockers before they're surprises.
- **Cost:** one LLM session per day, light tool use (~5–10 tool calls).
- **Failure mode:** if Linear is unreachable, the job fails loudly (cron alerts) — not silent.

---

## Future cron candidates (lower yield, defer)

| Opportunity | Effort | Benefit | Defer reason |
|---|---|---|---|
| **memory-audit** (quarterly) | Low | Flag stale memory entries for promotion-to-skill or deletion | Run once H5 telemetry shows memory_util_pct trending up |
| **Weekly stale-issue cleanup** | Low | Auto-close stale Linear issues | Operator should set the staleness threshold; not a default policy |
| **RSS/feed monitoring** | Medium | Competitive intelligence (`blogwatcher` skill exists) | Operator decides what to monitor |
| **Automated dependency updates** | Medium | npm outdated → PR with `npm update` | High risk of breaking changes; needs human review loop first |
