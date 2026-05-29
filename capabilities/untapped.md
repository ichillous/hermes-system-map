# Untapped Capabilities — Value Left on the Table

This document captures capabilities that exist but are rarely or never used. Each represents potential efficiency gain or new functionality.

## 🟢 High-Impact Untapped

### 1. Parallel Delegation (`delegate_task`)
**Current state:** Used for 1-3 parallel tasks in build pipeline sessions only. Most multi-repo work runs sequentially.

**The gap:** A user asks "fix the login bug in forge614 and update the docs in husna" — these two tasks are independent and should run in parallel. Instead, they often run sequentially because starting with `delegate_task` requires a conscious overhead check.

**Fix:** At task intake, check for independence boundaries:
- Different repos → parallel delegation
- Different file trees (no overlap) → parallel delegation
- Research + implement → parallel (research subagent + coding subagent)

**Savings estimate:** 40-60% reduction in wall-clock time for multi-repo tasks.

### 2. Proactive Session Search
**Current state:** Only used when user explicitly says "remember when" or "we did this before." Not triggered proactively when a task clearly references prior work.

**The gap:** User says "let's deploy forge614" — the agent should immediately session_search for "forge614 deploy" to recall the Cloudflare token, account ID, build issues, and custom domain setup from the previous deploy session. Instead, it starts from scratch.

**Fix:** Always session_search before beginning work on any project that has prior history. Current memory needs pruning to accommodate project-specific context.

### 3. Scheduled/Recurring Tasks (`cronjob`)
**Current state:** One active cron job (build pipeline run every ~1h).

**The gap:** No monitoring cron jobs (disk/memory alerts), no daily summaries, no weekly reports, no data-sync crons.

**Opportunities:**
- Daily GitHub issue summary for each project
- Daily Linear sprint health report
- Disk/memory/process monitoring with alerts
- Weekly codebase health scan (lint, test, outdated deps)
- RSS feed monitoring for competitors (blogwatcher skill exists!)

### 4. Webhook-Triggered Automation
**Current state:** No webhooks configured.

**The gap:** GitHub push events, Linear issue transitions, Stripe payment events — none trigger agent actions. Every workflow requires a user message or cron poll.

**Fix:** Wire up `webhook-subscriptions` to trigger on:
- GitHub push (auto-deploy to staging)
- Linear issue status change (auto-comment/label)
- Stripe event (invoice paid, subscription cancelled)

## 🟡 Medium-Impact Untapped

### 5. Browser Automation
**Current state:** Used occasionally for web research and dynamic content extraction.

**The gap:** Never used for form filling, multi-step web workflows, or visual testing.

**Fix:** Deploy browser for:
- Automated form submissions through web portals
- Cross-browser visual comparison
- Capturing screenshots of deployed builds for QA (dogfood skill)

### 6. Skills as Dynamic Memory
**Current state:** Skills are created after complex tasks but only if I remember to offer.

**The gap:** After every debugging session or novel workflow, a skill should be auto-saved. Currently, the user must request it.

**Fix:** After any task with 5+ tool calls or a novel workflow, automatically offer to save as a skill.

### 7. Memory Pruning & Strategy
**Current state:** Memory is 99% full (2,187/2,200 chars), containing a mix of durable facts and stale procedural notes.

**The gap:** Memory injection happens every turn but has almost no room left. New durable facts compete with stale entries. No automatic compaction.

**Fix:**
- Prune stale facts (script paths that no longer exist, fixed bugs)
- Move workflows to skills, keep only user preferences and environment facts
- Implement a memory TTL for certain fact categories

### 8. MCP Server Integration
**Current state:** No MCP servers configured despite having `native-mcp` skill.

**The gap:** Direct database queries, Slack integration, linear issue CRUD, and dozens of MCP server capabilities are available but not connected.

**Fix:** Configure MCP servers for:
- PostgreSQL (Neon) — direct queries
- Linear — issue CRUD without REST API
- GitHub — richer repo management
- Filesystem — broader file operations

## 🔴 Lower-Impact Untapped

### 9. Creative Skills (19 skills, 15 never used)
**Current state:** 19 creative skills available, 15 never invoked.

**The gap:** Architecture diagrams (excalidraw, architecture-diagram) get some use, but pixel-art, p5js, ascii-video, manim-video, sketch, and baoyu-comic/infographic have never been used.

### 10. ML/AI Platform Skills (7 skills, all never used)
**Current state:** vLLM, llama.cpp, HuggingFace Hub, DSPy, W&B, lm-eval-harness — all available, none used.

**The gap:** This Hermes instance runs on DeepSeek V4 Flash but could spin up alternative models locally (llama.cpp), fine-tune with DSPy, or run evaluations.

### 11. Social/Media Skills (5 skills, 4 never used)
**Current state:** Spotify, X/Twitter, GIF search, song generation — never used. YouTube content used rarely.

### 12. Productivity/Writing Skills (8 skills, most never used)
**Current state:** Google Workspace, Notion, Airtable, Obsidian — all wired but no credentials configured.

## Summary: Where to Invest

| Priority | Capability | Effort | Impact |
|----------|-----------|--------|--------|
| 1 | Parallel delegation on independence boundaries | Low (policy change) | Very High |
| 2 | Proactive session_search on project recall | Low (policy change) | High |
| 3 | Memory pruning (free space + strategy) | Low (one-time) | High |
| 4 | Additional cron jobs (monitoring, reports) | Medium | Medium-High |
| 5 | Webhook subscriptions | Medium | High |
| 6 | Offer skills auto-save after complex tasks | Low | Medium |
| 7 | MCP server configuration | Medium | Medium |
| 8 | Creative/ML skill exploration | Medium | Low-Medium |
