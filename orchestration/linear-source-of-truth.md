# Source of Truth — Linear "AIT" Team

> The planning + execution board for all AI/agentic work across **MacBook Claude Code**
> and the **cloud Hermes orchestrator** is the Linear team **AIT** (AI Teams):
> https://linear.app/chxllxus/team/AIT/overview
>
> This **supersedes** the file-based [`kanban-schema.json`](./kanban-schema.json), which is
> retained only as an offline fallback when Linear is unreachable.

## Why Linear, not a local file

One board both surfaces can read keeps planning coherent across machines: the cloud
orchestrator (DeepSeek V4 Flash) and the local Claude Code workers see the same issues,
states, dependencies, and history. Linear already carries the team description
*"Hermes, Claude Code and other agents use this as a source of truth for past and ongoing efforts."*

## Access

Use the **Linear MCP** (OAuth-connected: `mcp__claude_ai_Linear__*`) from both surfaces.
Do **not** hardcode the raw `LINEAR_API_KEY` (it was exposed once and should be rotated).

## Card → Linear mapping

| Kanban card field | Linear |
|---|---|
| column | issue **state** (Backlog → Todo → In Progress → In Review → Done; Canceled) |
| priority | issue **priority** (1=Urgent … 4=Low) |
| repo / model tier | **labels** (`repo:forge614-next`, `model:opus`…) |
| depends | **blockedBy** / **blocks** relations |
| acceptance | issue **description** (acceptance section) |
| verdict | a **comment** with the advisory verifier verdict + commit |
| worktree / lane | comment / link attachment to the PR |

## Loop (Linear-driven dispatcher)

```
every TICK:
  promote: Backlog issues whose blockedBy are all Done -> Todo
  capacity = WIP_LIMIT - count(In Progress)
  for issue in top(Todo, by priority, limit=capacity):
      worktree = git worktree add lane/<issue.identifier>
      set issue state = In Progress; spawn Claude Code worker (per-card model)
      on worker done:
          run verify.sh <repo> --full; comment the verdict; state = In Review
  reap In Review:
      verdict PASS + acceptance met -> open/merge PR; state = Done
      deny-list/cred/3-fail block        -> state = Backlog + comment "blocked: …"
```

The dispatcher loop itself stays a `no_agent` shell job (no token cost); workers cost tokens.
State states come from `mcp__claude_ai_Linear__list_issue_statuses` for AIT
(Todo, In Progress, In Review, Done, Backlog, Canceled, Duplicate).

## Standing issues (seeded 2026-06-04)

| ID | What |
|---|---|
| AIT-1 | forge614: close P0 tenant-isolation RLS gap (In Review — PR) |
| AIT-2 | forge614: bind tenant to session at login (blocks full close of AIT-1) |
| AIT-3 | J&F: harden data layer (Scans, rate limiting, sessions) |
| AIT-4 | this reconciliation — Linear as source of truth |
| AIT-5 | stand up the always-on multi-agent "company" roster |

See [`orchestrator-profile.md`](./orchestrator-profile.md) and [`dispatcher.md`](./dispatcher.md)
for how the planner and dispatcher use this board.
