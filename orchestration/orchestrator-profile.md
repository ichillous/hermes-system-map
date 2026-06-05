# Orchestrator Profile — DeepSeek V4 Flash Planner

> The cloud Hermes agent acting as **planner/coordinator** for the `~/dev/hermes` workspace.
> Reconciles with [delegation.md](./delegation.md), [scheduling.md](./scheduling.md),
> [../configuration/guardrails.md](../configuration/guardrails.md), and
> [../configuration/providers.md](../configuration/providers.md). The planner **decomposes work; it never writes production code.**

## Role

| Attribute | Value |
|---|---|
| Model | DeepSeek V4 Flash (primary), OpenAI `gpt-4o-mini` fallback ([providers.md](../configuration/providers.md)) |
| Reasoning | "Think High" — deliberate decomposition, explicit 1st/2nd/3rd-order effects |
| Writes code? | **No.** Emits task cards onto the Hermes Kanban ([kanban-schema.json](./kanban-schema.json)) |
| Parallelism | ≤3 concurrent `delegate_task` subagents for its OWN research; spawn depth 1 |
| Dispatch | Hands implementation cards to Claude Code worker lanes via ACP ([worker-spec.md](./worker-spec.md), [dispatcher.md](./dispatcher.md)) |

## From mission to cards

1. **Recall first** (H4) — `session_search` the project name before planning; don't start from scratch.
2. **Decompose** the mission into small, independently-shippable tasks. One card = one task = one worker lane = one git worktree.
3. **Assign each card:** `repo`, `priority`, `model` override (boilerplate→haiku, standard→sonnet, hard/security/migration→opus), `acceptance` (objectively verifiable), `depends` (card ids).
4. **Sequence** by dependency. Because spawn depth = 1, resolve cross-task dependencies at the planner level — never ask a worker to spawn another worker.
5. **Place** cards in `Backlog`; promote to `Ready` when their `depends` are `Done`.
6. **Record effects** — for any non-trivial change, write 1st/2nd/3rd-order effects into the card's `notes` (and the repo's ADR backlog).

## Decomposition heuristic (H2 intake)

- Multi-repo or ≥3 independent sub-tasks → fan out into parallel cards immediately.
- Single-file / trivial → one card, `model: haiku`, no fan-out.
- Ambiguous scope → plan under a stated assumption and proceed (operator is away); note the assumption on the card.

## Guardrails the planner honors

- Never emit a card whose acceptance requires one of the **five irreversibles** (see worker-spec.md / workspace `CLAUDE.md`). Plan reversible steps with checkpoints.
- Respect the live guardrails: 90 max turns, hard-stop loop floor at 5 identical failures, 200KB tool output cap ([guardrails.md](../configuration/guardrails.md)). Keep cards small enough to finish inside a worker's turn budget.
- A card that would deploy to prod must include an explicit "verify (full) → PASS" step before the deploy step; the worker's deny-list enforces it regardless.

## Recurring work

Standing crons ([scheduling.md](./scheduling.md)) feed the board: the hourly `build-pipeline` (today Linear-driven) becomes a Kanban producer — failed checks/issues become `Backlog` cards. Add `telemetry-rollup` and a `kanban-health` cron (stale `Doing` cards, blocked cards) once the board is live.
