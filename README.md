# Hermes System Map

**Comprehensive system documentation for the Hermes Agent orchestrator.**

Hermes is a multi-agent orchestration platform built by **Nous Research**. This repository documents the specific instance running on DeepSeek V4 Flash, connected via Telegram, with access to files, browser, terminal, GitHub, MCP servers, and 60+ domain-specific skills.

## Core Identity

| Attribute | Value |
|-----------|-------|
| **Platform** | Hermes Agent (Nous Research) |
| **Foundation Model** | DeepSeek V4 Flash |
| **Provider** | api.deepseek.com |
| **Model Class** | Fast reasoning, strong coding, non-vision native |
| **Gateway** | Telegram (primary), CLI (secondary) |
| **Host** | Linux 6.8.0 (x86_64) |
| **Python** | 3.13.5 |
| **Node.js** | 20.19.2 |
| **Max Tool Turns** | 90 per session |
| **Session Timeout** | 1800s gateway, 600s clarify |
| **Memory** | 2,200 chars (~2.2KB) persistent key-value store, injected every turn |

## High-Level Architecture

```
User (Telegram / CLI)
   │
   ▼
┌─────────────────────────────────────┐
│         Gateway Layer               │
│  Telegram Bot ←→ Hermes Core       │
└──────────┬──────────────────────────┘
           │
           ▼
┌─────────────────────────────────────┐
│      Decision Engine (LLM)         │
│  DeepSeek V4 Flash — 90 max turns │
│  Tool selection, reasoning, code   │
└──────────┬──────────────────────────┘
           │
           ▼
┌─────────────────────────────────────┐
│         Tool Execution Layer        │
│                                    │
│  ┌─────────────────────────────┐   │
│  │  Direct Tools               │   │
│  │  - Terminal (bash)          │   │
│  │  - File Read/Write/Patch    │   │
│  │  - Code Execution (Python)  │   │
│  │  - Browser (navigation)     │   │
│  │  - Web Search/Extract       │   │
│  │  - Vision (auxiliary model) │   │
│  └─────────────────────────────┘   │
│                                    │
│  ┌─────────────────────────────┐   │
│  │  Orchestration Tools        │   │
│  │  - delegate_task (parallel) │   │
│  │  - cronjob (scheduled)      │   │
│  │  - session_search (recall)  │   │
│  │  - memory (persist facts)   │   │
│  └─────────────────────────────┘   │
│                                    │
│  ┌─────────────────────────────┐   │
│  │  Domain Skills (60+)        │   │
│  │  - GitHub, Linear, Notion   │   │
│  │  - Cloudflare, Vercel       │   │
│  │  - YouTube, Spotify, Social │   │
│  │  - MLOps, Data Science      │   │
│  │  - Design, Creative, Gaming │   │
│  └─────────────────────────────┘   │
└──────────┬──────────────────────────┘
           │
           ▼
┌─────────────────────────────────────┐
│         Sub-Agent Layer             │
│  delegate_task → up to 3 parallel   │
│  leaf agents (isolated context)     │
│  ACP agents (Claude Code, Codex)    │
│  Orchestrator agents (nested)       │
└─────────────────────────────────────┘
```

## Task Flow (End to End)

1. **Ingress** — User message arrives via Telegram DM or CLI. Gateway layer parses platform, chat ID, message text.
2. **Context Assembly** — System prompt is assembled: base instructions + memory (persistent facts) + skills (matched expertise) + session history + conversation history.
3. **Reasoning** — DeepSeek V4 Flash processes the assembled context, selects a strategy, and either calls a tool directly or delegates to subagents.
4. **Tool Execution** — Direct tools run (terminal, file ops, API calls, browser). Code execution handles multi-step logic (loops, conditionals, filtering).
5. **Delegation** — For complex/parallel work, `delegate_task` spawns 1-3 isolated subagents with their own terminal and toolset. Results are summarized back.
6. **Scheduling** — For recurring tasks, `cronjob` creates persistent schedules that fire independently.
7. **Response** — Final result is formatted and delivered to the origin chat (Telegram or CLI).
8. **Memory Update** — New durable facts (user preferences, environment quirks, workflow patterns) are saved to persistent memory.

## Repository Structure

```
hermes-system-map/
├── README.md              ← You are here
├── capabilities/          ← Tool inventory, skill catalog, integrations
│   ├── tools.md           — Every tool: what, when, how often
│   ├── skills-index.md    — All 60+ skills cataloged
│   ├── integrations.md    — External APIs and services wired in
│   └── untapped.md        — Capabilities rarely or never used
├── orchestration/         ← Multi-agent architecture
│   ├── delegation.md      — How parallel subagents work
│   ├── scheduling.md      — Cron jobs and recurring tasks
│   ├── memory.md          — What persists, what resets
│   └── self-improvement.md — Learning loops and skill authoring
├── workflows/             ← Standard operating procedures
│   ├── standard-flow.md   — The common task lifecycle, decision tree, intake heuristic
│   ├── debugging.md       — Multi-phase root cause analysis
│   └── deployment.md      — CI/CD and deploy orchestration (+ M3 pitfall block)
├── configuration/         ← Settings, constraints, environment
│   ├── config.yaml        — Full config annotated (source of truth)
│   ├── config.md          — Prose narrative version of config.yaml
│   ├── environment.md     — OS, runtimes, network
│   ├── guardrails.md      — Hard limits and safety constraints (extracted from config.md)
│   └── providers.md       — LLM provider configuration (extracted from config.md)
└── assessment/            ← Performance and self-critique
    ├── bottlenecks.md     — Where the system slows down
    ├── underutilization.md — Parallelism, skills, integrations not used
    └── FOR_REVIEW.md      — Executive summary for external reviewer
```

## Quick Start (for this instance)

- **Chat**: Telegram DM with @ChxllxusBot
- **CLI**: `source /opt/hermes/.venv/bin/activate && hermes`
- **Config**: `/opt/data/config.yaml`
- **Skills**: `/opt/data/skills/` (built-in), `~/./skills/` (custom)
- **Webhook subscription**: Connect services to trigger agent actions
- **Scheduled runs**: `hermes cron` or create a cronjob via the agent

## Key Capabilities at a Glance

| Area | Strength | Limitation |
|------|----------|------------|
| Coding (Python) | Strong — full stdlib, sandboxed execution | No npm/pip install inside execute_code |
| Shell access | Full bash terminal, git, npm, docker | npm cache EACCES; HOME path issues |
| File operations | Read/write/patch/search with fuzzy matching | 100KB read cap, 50KB stdout cap |
| Delegation | 3 parallel subagents, isolated contexts | Max spawn depth 1 (no nesting) |
| Scheduled tasks | Cron jobs with Hermes agent loop | No persistent queue persistence |
| Web research | Browser navigation, search, extraction | Browser can be slow; .app TLD blocked |
| Memory | 2,200 chars persistent key-value | Tiny — fills fast with a few long entries (see H1 policy) |
| Skills | 60+ domain-specific | Must be loaded explicitly; not auto-selected |
| Vision | Auxiliary model (auto-detected) | Not native — extra hop, increased latency |
