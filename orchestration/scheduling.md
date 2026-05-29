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

## Gap Analysis

| Opportunity | Effort | Benefit |
|------------|--------|---------|
| **Disk/memory monitor** cron job | Low | Catch OOM and disk-full before they crash builds |
| **Daily Linear sprint report** | Low | Morning summary of blockers and progress |
| **Weekly stale-issue cleanup** | Low | Auto-close stale Linear issues |
| **RSS/feed monitoring** | Medium | Competitive intelligence (blogwatcher skill exists) |
| **Automated dependency updates** | Medium | npm outdated → PR with `npm update` |
