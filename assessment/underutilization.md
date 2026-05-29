# Underutilization — Resources Not Fully Exploited

## 1. Parallel Delegation

**Current state:** Used in ~10% of eligible tasks. Most multi-repo/multi-file work runs sequentially.

**Eligible tasks I've run sequentially that should have been parallel:**
- Investigating deployment for forge614 + husna + husnafe (3 independent projects)
- Fixing build errors across multiple files
- Researching + implementing (research agent + coding agent in parallel)

**What it would take:** Conscious independence check at task intake. "Are these N subtasks independent?" If yes → delegate_task.

**Savings:** 40-60% wall-clock time reduction on multi-file/repo tasks.

## 2. Proactive Session Search

**Current state:** Used only when user says "remember when" or "we did this before." Not triggered proactively.

**Missed opportunities:** Every session that references a prior project should start with `session_search`. "Deploy forge614" should trigger a search for previous deploy attempts. No need to rediscover the Cloudflare account ID, the wrangler HOME workaround, or the OpenNext build issues.

**What it would take:** Policy: before any project work, session_search the project name.

## 3. Cron Jobs (Scheduled Automation)

**Current state:** 1 active job (build pipeline). **Three high-yield additions specified in M4** — see [orchestration/scheduling.md#proposed-cron-jobs-m4--specified-not-just-suggested](../orchestration/scheduling.md#proposed-cron-jobs-m4--specified-not-just-suggested).

After M4 ships, the cron landscape becomes:
- `build-pipeline` (existing, hourly) — Linear-driven autonomous fixes
- `telemetry-rollup` (M4, weekly Mon) — H5 KPI report to Telegram
- `disk-memory-monitor` (M4, every 30m) — OOM/disk-full early warning
- `linear-sprint-health` (M4, daily 08:30) — open P0/blockers summary

**Deferred** (lower yield or higher risk): memory-audit, stale-issue cleanup, RSS monitoring, automated dependency updates. See M4 future-cron table for rationale.

## 4. Webhook-Triggered Automation

**Current state:** Zero webhooks configured.

**Missed opportunities:**
- GitHub push → auto-deploy to staging
- Linear issue status change → auto-triage
- Stripe event → auto-notification

**What it would take:** Configure webhook endpoints via the `webhook-subscriptions` skill.

## 5. Skills as Dynamic Memory

**Current state:** Skills are created only when I remember to offer after complex tasks.

**Missed opportunities:** Every debugging session, every deployment, every novel workflow should produce a skill. Currently, most complex-task knowledge walks away at session end.

**What it would take:** Automatic skill creation offer after any task with 5+ tool calls or a novel workflow. This is already in my instructions but I don't consistently follow it.

## 6. MCP Server Integration

**Current state:** No MCP servers configured.

**Missed opportunities:**
- PostgreSQL MCP → direct database queries
- Linear MCP → issue CRUD without REST API
- GitHub MCP → richer repo management
- Filesystem MCP → broader file operations

**What it would take:** Configure MCP servers via the `native-mcp` skill. Each server adds a toolset.

## 7. Browser Automation

**Current state:** Used for occasional web research and content extraction.

**Missed opportunities:**
- Visual QA of deployed builds (screenshot + compare)
- Multi-step web form automation
- Automated testing workflows

## 8. Environment-Specific Optimizations

**Current state:** Repeatedly hit EACCES on HOME/.config, each time re-learning the workaround.

**Fix:** Memory already contains the wrangler HOME workaround. But the npm EACCES workaround should also be saved and the build-pipeline skill should include it as a pitfall step.

## Summary: Quick Wins

| # | Change | Effort | Impact |
|---|--------|--------|--------|
| 1 | Parallel delegation on repo boundaries | Policy only | High |
| 2 | Proactive session_search before project work | Policy only | High |
| 3 | Create 3 monitoring cron jobs | 10 min | Medium |
| 4 | Auto-offer skill creation after complex tasks | Policy only | Medium |
| 5 | Prune memory to free space | 5 min | Medium |
| 6 | Patch build-pipeline skill with HOME workaround | 1 min | Low (but repeated) |

Items 1-2 require no code changes — just a behavioral adjustment in how I approach tasks. Item 5 (memory pruning) I can do right now.
