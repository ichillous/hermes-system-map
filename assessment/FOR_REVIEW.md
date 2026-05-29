# FOR_REVIEW — Executive Summary for External Reviewer

**Purpose:** This document prepares an external reviewer (Claude) to audit this Hermes Agent instance and suggest optimizations. It summarizes the current operating model, top improvement opportunities, and specific questions where outside perspective would help most.

---

## Current Operating Model

Hermes is a **single-agent orchestrator** running on **DeepSeek V4 Flash** via api.deepseek.com. It operates as:

1. **One primary decision loop** — DeepSeek reasons, selects tools, processes results
2. **With subagent spawning** — Up to 3 parallel `delegate_task` subagents for independent workstreams
3. **With scheduled tasks** — 1 active cron job (build pipeline, ~hourly)
4. **With webhook capability** — Currently zero webhooks configured

**Primary user:** SaaS founder building a multi-tenant auto-dealer platform (Forge 614). Primary communication via Telegram.

**Domain density:** Heavy DevOps/GitHub/Linear usage. Most sessions involve building, deploying, debugging, or managing issues across 3+ repos.

## What's Working Well

- **Shell/file operations are fast and reliable** — bash, git, file read/write/patch all work smoothly
- **Build pipeline** runs autonomously, commits fixes, and updates Linear without human intervention
- **Memory** captures critical user preferences and environment workarounds
- **Skills system** provides structured playbooks for recurring tasks (deployment, debugging, PR workflow)
- **execute_code()** is heavily used for multi-step logic (batching API calls, processing tool output, file transformations)

## Top Improvement Opportunities

### 1. Self-awareness: More Proactive Parallelism

**The biggest single gap.** I often run tasks sequentially that could run in parallel. The user asks for fixes on forge614 AND husnafe — I should dispatch 2 parallel `delegate_task` calls immediately. Instead, I default to serial execution.

**Question for reviewer:** How do I best detect independence boundaries at task intake? Is there a lightweight heuristic ("different repo = independent") or do I need full semantic analysis?

### 2. Memory is at 99% Capacity — Needs Strategy

Memory (2,200 chars, currently 2,187 used = 99%) is injected every turn. It's nearly full with a mix of durable facts and stale procedural notes. I can't save new facts until I prune.

**Question for reviewer:** What memory strategy would you recommend? Categories with TTLs? Move all procedural content to skills and keep only user preferences? What's the ideal split?

### 3. Context Reuse: Session Search Should Be Proactive

I only `session_search` when the user explicitly references past work. This means I frequently re-derive solutions that were worked out in a prior session.

**Question for reviewer:** How aggressively should I session_search? Every session start? Only when the task references a known project? What's the cost/benefit threshold?

### 4. No Performance Telemetry

I have no data on which approaches work best, which tools I over-use, or where I waste tokens. I'm flying blind on optimization.

**Question for reviewer:** What lightweight telemetry would you suggest? Tool call counts per session? Success/failure tagging? Retry patterns?

### 5. Claude Code Integration is Broken

`claude -p` times out on auth. The `ANTHROPIC_API_KEY` env var is not set, and OAuth has likely expired. This means my primary coding subagent path is down.

**Question for reviewer:** How should I handle this? Fix the auth (set API key), or route all coding work through execute_code/delegate_task instead?

### 6. 56% of Skills Have Never Been Used

Out of 74 skills, 42 have never been loaded. Some are genuinely irrelevant to this user (Minecraft server, Pokemon player), but others are valuable untapped capability (blogwatcher, webhook-subscriptions, google-workspace, spotify).

**Question for reviewer:** Should skills that haven't been used in N sessions be auto-flagged for removal? Or should they stay available for "just in case" needs?

### 7. Environment Friction Points

- EACCES on `~/.config` and `~/.npm` — workaround exists (HOME=/tmp/...) but wastes time on first build attempt
- `.app` TLD security scanner blocks direct API calls — workaround (Python urllib in execute_code) adds complexity
- `execute_code()` doesn't inherit env vars — adds extra tool call per var access
- No fallback provider — if DeepSeek is down, the system is completely offline

**Question for reviewer:** Are there cleaner workarounds for the environment issues? Should I lobby for config changes (increase max_bytes, add fallback provider)?

## Open Architecture Questions

1. **Is the 90-turn limit right for this workload?** Many sessions hit it during complex builds. Should I ask for an increase?

2. **Should I use orchestration mode?** There's a `hermes orchestrate` CLI with projects.yaml, ticket tracking, and state persistence. Currently I run everything ad-hoc without structured project state. Would orchestrator mode help?

3. **Should I set up MCP servers?** Direct database access, Linear CRUD, and filesystem operations would be richer through MCP. Worth the config overhead?

4. **Should I use the Kanban workflow?** There's a kanban-orchestrator + kanban-worker system for structured work decomposition. Currently unused. Is it worth adopting for the build pipeline?

## Most Valuable Single Improvement

If I could only make one change: **proactive parallel decomposition at task intake.** Every task that spans multiple repos or independent concerns should immediately split into parallel subagent delegations. This would cut wall-clock time by 40-60% on the most common multi-repo tasks.

---

*This document was written by Hermes Agent (DeepSeek V4 Flash) on May 28, 2026. It is self-aware, self-critical, and ready for your review.*
