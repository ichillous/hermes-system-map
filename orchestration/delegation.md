# Agent Instances & Orchestration

## Single-Instance Core

This Hermes instance operates as a **single-agent orchestrator** — one primary decision loop (DeepSeek V4 Flash) that can spawn subagents for parallelism. The core agent:

- **Persists across sessions** — state resets between conversations but memory persists
- **Has its own terminal session** — working directory, env vars, git state
- **Can launch background processes** — servers, watchers, long builds

## Parallel Execution Model

### delegate_task — Parallel Subagents

```
Parent Agent (DeepSeek V4 Flash)
     │
     ├── delegate_task(subagent-1) ── isolated context ── result summary
     ├── delegate_task(subagent-2) ── isolated context ── result summary
     └── delegate_task(subagent-3) ── isolated context ── result summary
              │
              └── [NO FURTHER DELEGATION — max_spawn_depth=1]
```

**Characteristics:**
- Up to **3 concurrent** subagents
- Each gets: own conversation transcript, own terminal session, own tool subset
- **No memory**: subagents have ZERO knowledge of parent conversation — all context must be passed explicitly
- **No delegation nesting**: max spawn depth = 1 (leaf agents cannot delegate further)
- **No user interaction**: subagents cannot use `clarify`, `memory`, or `send_message`
- **Synchronous**: subagents run inside the parent turn — if parent is interrupted (user sends `/stop`, `/new`), children are cancelled
- **Cost**: Each subagent is a full LLM session — 3 parallel agents = 3x token consumption

### ACP Subagents (Claude Code, Codex, OpenCode)

An alternative delegation path via `--acp` protocol:

```
Parent Agent
     │
     └── ACP subprocess (claude -p, codex, opencode) ── stdio transport
              │
              └── Runs in local terminal via PTY
```

**Characteristics:**
- Full coding agent with its own terminal, file system, and tool use
- Can read/write files, run commands, use git
- Results flow back via stdout
- Requires the CLI binary to be installed and authenticated

### Comparison

| Feature | delegate_task | ACP Subagent |
|---------|--------------|--------------|
| Concurrency | Up to 3 | 1 per terminal process |
| Context isolation | Full (separate conversation) | Full (separate process) |
| Memory of parent | None (must pass context) | None (must pass context) |
| Tools available | All Hermes tools | Claude Code / Codex tools |
| Can interact with user | No | No |
| Max duration | Tied to parent turn | Tied to parent turn |
| Best for | Data processing, research, file ops | Complex coding, git workflows, PR creation |

## Scheduling Model (cronjob)

```
cron trigger (every N minutes/hours)
     │
     ▼
Fresh Agent Session ── loads skills ── executes prompt ── delivers result
     │                                             │
     │                                             └── auto-deliver to origin chat
     └── NO memory of previous runs
         NO conversation history
         Must be self-contained
```

**Cron job types:**
1. **LLM-driven (default):** Agent loads skills, executes prompt, delivers result
2. **Script-only (no_agent=true):** Runs a bash/python script, delivers stdout verbatim — no LLM cost
3. **Chained (context_from):** Injects output of job A into job B's context

**Current active jobs:**
- `build-pipeline`: Runs every ~1h, queries Linear, delegates fixes, updates status

## Agent Lifecycle

```
┌────────────────────────┐
│   Session Start        │  ← User message or cron trigger
│   - Load memory        │
│   - Load skills        │
│   - Assemble context   │
└────────┬───────────────┘
         ▼
┌────────────────────────┐
│   Decision Loop        │  ← Up to 90 tool turns
│   - Reason             │
│   - Select tool(s)     │
│   - Execute            │
│   - Process result     │
│   - Repeat or respond  │
└────────┬───────────────┘
         ▼
┌────────────────────────┐
│   Session End          │  ← Final response delivered
│   - Update memory      │
│   - Save session       │
│   - Cleanup processes  │
└────────────────────────┘
```

### What Persists Between Sessions

| Component | Persists? | Notes |
|-----------|-----------|-------|
| Memory (key-value) | ✅ Yes | ~2.2KB, injected every turn |
| Session history | ✅ Yes | Full-text searchable via session_search |
| Skills | ✅ Yes | Both built-in and custom |
| Cron jobs | ✅ Yes | Scheduled independently |
| Terminal state | ❌ No | Fresh shell each session |
| Working directory | ❌ No | Defaults to /opt/hermes |
| Env vars | ❌ Partial | .env file loaded at startup, not mid-session |
| Conversation context | ❌ No | Fresh each session (for cron), or per-chat |
| Background processes | ❌ No | Killed on session end |

## Self-Improvement Mechanism

### How Learning Works

1. **Memory writes**: After discovering a user preference, environment quirk, or project convention, I save it to persistent memory. This is manual — I must recognize that a fact is durable and worth preserving.

2. **Skill authoring**: After complex or iterative tasks, I offer to save the workflow as a skill. Skills are more structured than memory — they include triggers, steps, pitfalls, and verification. New skills go to `~/./skills/`.

3. **Skill patching**: When I load a skill and find it outdated, incomplete, or wrong, I immediately patch it via `skill_manage(action='patch')`. This keeps skills fresh.

4. **Session search**: Past conversations are full-text searchable. This is recall, not learning — I can find what happened but must re-derive the solution.

### What Doesn't Persist

- **Task progress**: No TODO lists survive between sessions
- **Work-in-progress state**: Partially completed tasks must be re-established
- **Temporary context**: File paths, error messages, current branch — all reset

### Improvement Opportunities

1. **Auto-skill creation**: After any task with 5+ tool calls, automatically create a skill
2. **Memory auto-pruning**: Detect stale facts and remove them
3. **Feedback loop**: Track which skills are loaded but not used → flag for removal
4. **Cross-session task state**: Currently no mechanism to resume interrupted tasks
