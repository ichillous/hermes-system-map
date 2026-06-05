# C4 — Hermes Workspace (Coordinator-First Autonomous Development)

> Rendered Mermaid C4 for the workspace orchestration. Source of truth for the
> orchestration layers: [`../../orchestration/`](../../orchestration/). Renders natively on GitHub.

## Level 1 — System Context

```mermaid
C4Context
  title Hermes Coordinator-First Autonomous Development

  Person(op, "Operator (Isiah)", "Away; Telegram + occasional CLI")

  System_Boundary(cloud, "Cloud — Hostinger VPS") {
    System(hermes, "Hermes Orchestrator", "DeepSeek V4 Flash · planner/decomposer · never codes")
    SystemDb(kanban, "Hermes Kanban", "Backlog→Ready→Doing→Review→Done/Blocked")
    System(dispatch, "Dispatcher Loop", "Pulls Ready · spawns 1 worker per card (ACP)")
  }

  System_Boundary(local, "Worker lanes") {
    System(worker, "Claude Code Worker", "Isolated git worktree · one task")
    System(gates, "Deterministic Gates", "deny-list · auto-commit · advisory verifier")
  }

  System_Boundary(prod, "Production") {
    System_Ext(vercel, "Vercel", "husnafe, nextjs-with-supabase")
    System_Ext(cf, "Cloudflare Workers", "forge614-next (OpenNext)")
    System_Ext(amplify, "AWS Amplify", "J-and-F-Auto-Columbus")
    SystemDb_Ext(supabase, "Supabase / Drizzle", "Postgres + RLS")
  }

  Rel(op, hermes, "Mission via Telegram")
  Rel(hermes, kanban, "Decomposes into cards")
  Rel(dispatch, kanban, "Pulls Ready")
  Rel(dispatch, worker, "Spawns worker (per-card model)")
  Rel(worker, gates, "Every tool call")
  Rel(gates, prod, "Deploy ONLY if verifier=PASS")
  Rel(worker, kanban, "Updates status + verdict")
```

## Level 2 — Container (one worker lane)

```mermaid
C4Container
  title Worker Lane + Gates (one Kanban card)

  System_Boundary(lane, "Worker lane") {
    Container(cc, "Claude Code worker", "node", "Implements one card in lane/<id> worktree")
    Container(deny, "deny-irreversibles.sh", "bash", "PreToolUse: hard-block the 5 irreversibles (exit 2)")
    Container(ac, "auto-commit.sh", "bash", "PostToolUse: repo-aware checkpoint, fail-open")
    Container(vf, "verify.sh", "bash", "Stop: typecheck/build/test → verdict JSON")
  }
  SystemDb(board, "board.jsonl", "Kanban state")
  System_Ext(prod, "Deploy target", "Vercel/CF/Amplify")

  Rel(cc, deny, "each Bash/Edit/Write")
  Rel(cc, ac, "after each edit")
  Rel(cc, vf, "on stop / before deploy")
  Rel(vf, board, "verdict attached to card")
  Rel(cc, prod, "deploy IFF verifier-<repo>.json = PASS")
```

See [`c4-structurizr` skill](../../../.claude/skills/c4-structurizr/) for the Structurizr DSL source and how per-repo C4 diagrams are generated.
