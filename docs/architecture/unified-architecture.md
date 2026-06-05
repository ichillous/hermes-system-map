# Hermes + Claude Code — Unified Architecture (2026-06)

> Canonical, single-source architecture for the Hermes + Claude Code autonomous-engineering system.
> **Supersedes** the disjoint per-plane views in [`../../assessment/CLAUDE_REVIEW.md`](../../assessment/CLAUDE_REVIEW.md) (cloud-orchestrator findings) and the README single-agent diagram. The reconciliation work this doc frames is tracked cloud-side in [`../../assessment/IMPLEMENTATION_PLAN.md`](../../assessment/IMPLEMENTATION_PLAN.md), in detail in [`../../assessment/ARCHITECTURE_AUDIT_2026-06.md`](../../assessment/ARCHITECTURE_AUDIT_2026-06.md), and locally in `harness/`.
> Status date: **2026-06-04**.

## Executive framing

Hermes is a two-plane autonomous-engineering system. **Cloud Hermes** — DeepSeek V4 Flash on a Hostinger VPS, reached over Telegram — is the strategic plane: it takes an operator goal, decomposes it, and emits tracked work. The **local Claude Code harness** is the execution plane: each unit of work runs in an isolated git worktree as a single-task worker lane, wrapped by deterministic safety hooks (a PreToolUse deny-list, a PostToolUse auto-commit, and an advisory Stop verifier that is the *sole* production-deploy gate). The two planes are bridged by the **Linear "AIT" board**, the durable control plane both planes read and write so cloud planning and local execution share one source of truth. The system is real-but-partial: both ends are built and tested, while the dispatcher that bridges them is still largely documentation. This document is the reconciled view of where the system is and what closes the gap to a coherent always-on company.

## The control plane, end to end

One coherent path runs from an operator goal in Telegram to production and back to the board:

1. **Operator goal** arrives via Telegram to cloud Hermes.
2. **Hermes decomposes** the goal into discrete, acceptance-bearing tasks. The planner emits work but never writes production code.
3. **Linear AIT issues** are created — one per task, carrying `repo:*` and `model:*` labels and `blockedBy` relations (the structured metadata routing depends on).
4. **The dispatcher** ticks: it promotes `Backlog → Todo` when an issue's `blockedBy` are all `Done`, computes capacity against the WIP limit (3), and for each `Todo` issue sets `In Progress`, creates an isolated `git worktree`, and spawns one Claude Code worker.
5. **The isolated worker lane** executes the single task in its worktree, passing every action through three deterministic gates.
6. **Deterministic gates**: the **deny-list** (PreToolUse) hard-blocks the five irreversibles; **auto-commit** (PostToolUse) checkpoints each edit for rollback; the **advisory verifier** (Stop) runs typecheck+build+test and writes a PASS/FAIL verdict — a `--full` PASS is the *only* thing that unlocks a production deploy.
7. **Production targets** — Vercel, Cloudflare Workers, AWS Amplify, Supabase/Drizzle — are reached only behind that PASS gate.
8. **Status writes back to AIT**: state transitions (`In Progress → In Review → Done`/`Blocked`) and the verdict comment return to the board, closing the loop.

```mermaid
flowchart TD
    OP([Operator goal]) -->|Telegram| H["Cloud Hermes<br/>DeepSeek V4 Flash (planner)"]
    H -->|decompose: never writes prod code| AIT[("Linear AIT board<br/>durable source of truth")]
    AIT -->|"promote Backlog→Todo<br/>when blockedBy all Done"| D{"Dispatcher loop<br/>WIP=3, capacity check"}
    D -->|"set In Progress<br/>git worktree add"| W["Claude Code worker lane<br/>isolated worktree, one task"]

    subgraph GATES["Deterministic gates (per lane)"]
      direction TB
      G1["deny-list — PreToolUse<br/>hard-block 5 irreversibles"]
      G2["auto-commit — PostToolUse<br/>rollback checkpoints"]
      G3["verifier — Stop (advisory)<br/>--full PASS = SOLE deploy gate"]
    end

    W --> G1 --> G2 --> G3
    G3 -->|PASS only| PROD["Production<br/>Vercel · Cloudflare · Amplify · Supabase/Drizzle"]
    G3 -.->|FAIL = advisory, no deploy| W
    G3 -->|verdict + state| AIT
    PROD -->|deploy status| AIT
    AIT -.->|read-your-writes| H
```

## Two planes, one system

| | **Cloud Hermes** (strategic) | **Claude Code harness** (execution) | **Linear AIT** (control plane) |
|---|---|---|---|
| **Role** | Planner / scheduler / orchestrator | Isolated executor + safety + verification | Durable shared state |
| **Owns** | Goal decomposition, cron-driven standing loops, long-term memory, model/tier policy | Worktree-per-task lanes, deny-list, auto-commit, the verifier deploy gate | Issue state, labels, `blockedBy` relations, verdict comments |
| **Never does** | Write production code | Decide what to build | Execute or plan (it is read/write state only) |
| **Substrate** | DeepSeek V4 Flash, Telegram, VPS, `config.yaml` | `.claude/` hooks + subagents + skills + MCP, git worktrees | Linear team AIT (`mcp__claude_ai_Linear__*`) |

The boundary is strict: Hermes **plans and schedules** but emits issues, not diffs; the harness **executes and verifies** in isolation but does not choose the work; AIT is the only place both planes durably read and write, which is what makes cloud planning and local execution one system rather than two. The split-brain risk — a file board (`board.jsonl` / `kanban-schema.json`) competing with AIT as system of record — is resolved here in favor of AIT, with any local file board demoted to a regenerable offline cache (Linear wins on conflict).

## Safety model

Safety comes from infrastructure, not human gates — there is no staging environment by design, so the harness must be self-protecting.

**The five irreversibles** (enforced by `deny-irreversibles.sh`, mirrored in `permissions.deny`):
1. `rm -rf` outside the workspace.
2. `git push --force`/`--force-with-lease` to `main`/`master`/`prod`/`production`.
3. Destructive prod SQL (`DROP`/`TRUNCATE`/unqualified `DELETE`·`UPDATE`/`DROP COLUMN`) via a DB client.
4. Delete/overwrite secrets, `.env*`, `.harness-mem/`, `.remember/`.
5. Production deploy/publish without that repo's exact `PASS` verifier verdict.

**The three hooks:**
- **`deny-irreversibles.sh`** (PreToolUse) — hard-blocks via per-segment `shlex` tokenization (not naive regex), so a compound command like `git reset origin/main && git push -f origin feature` is parsed segment-by-segment without false positives. Exits 2 to block, logs to `.agent/blocked.log`, and **fails open** on parse errors. Backed by a **54/54** test battery (42 core five-irreversibles + 12 MCP-coverage cases; the stale "35/35" in `plan.md` is corrected). As of 2026-06 it also gates **MCP tool calls** (`mcp__*`) for destructive DB queries and prod-deploy tools — closing the structural hole described below.
- **`auto-commit.sh`** (PostToolUse) — resolves the edited file's enclosing repo and writes `wip(agent)` rollback checkpoints; always exits 0, honors the `HERMES_AUTOCOMMIT=0` kill switch, and refuses to commit `.harness-mem/`/`.remember/`/`.env` paths.
- **`verify.sh`** (Stop + SubagentStop) — the **sole prod-deploy gate**; writes `.agent/verifier-<repo>.json`.

**Why advisory, not blocking.** The verifier always exits 0 and never blocks the agent loop; its verdict is consumed *out of band* by the deploy gate (deploy reads `verdict == PASS`). Advisory-not-blocking keeps a noisy or slow check from wedging an otherwise-productive lane while still making PASS a hard precondition for the one irreversible that matters — shipping to prod.

**Two recently-corrected verifier postures:**
- **macOS-portable timeout** — `verify.sh` now resolves `timeout → gtimeout → unbounded`. Stock macOS lacks GNU coreutils `timeout`, which previously returned `rc=127` and pinned the deploy gate *closed* with false-FAILs. This un-stuck the gate.
- **Lint-advisory split** — lint runs and is recorded but never flips the verdict, which gates on typecheck+build+test only. Verified live: `verifier-forge614-next.json` shows `lint:"fail"` with overall `verdict:"PASS"`. Style lint should never block a deployable build.

**The (former) structural hole — now closed.** The deny-list originally watched only `Bash|Edit|Write|MultiEdit|NotebookEdit` — blind to MCP tool calls. A destructive query via the Supabase MCP (saved only by its `--read-only` flag) or a deploy via a Vercel/Cloudflare/Amplify MCP bypassed every gate. The 2026-06 change adds an `mcp__.*` PreToolUse matcher and teaches the hook to branch on `tool_name`: class-3 SQL patterns apply to `tool_input.query/sql/statement` for DB MCP servers, and the class-5 PASS gate applies to deploy MCP tools. The next step is **OS-level sandboxing** (filesystem scope + network egress allowlist) so the model shifts from "block the 5 worst things" to "deny-by-default, allow the known-safe" — see the backlog.

## Mid-2026 SOTA alignment

Against mid-2026 Claude Code / Agent SDK state of the art, the safety primitives are excellent and the leverage is mostly unclaimed.

| Capability | Used today | Gap | Adoption recommendation |
|---|---|---|---|
| **Subagents** | 4 scoped agents (planner, codebase-researcher, implementer, verifier) | No role specialization (PM/EM/reviewer/SRE) | Pin dated IDs; add role agents on top of the 4 stage agents |
| **Skills** | 8 docs-as-code generators (progressive-disclosure shape) | None package the orchestration/worker workflow itself | Add a Haiku-tier `docs`/`boilerplate` agent mapped to existing skills |
| **Hooks** | 3 points (deny-list, auto-commit, verifier) + new MCP gate | No SessionStart/PreCompact/UserPromptSubmit | Add lifecycle hooks for session continuity |
| **Plugins / marketplace** | None; harness shipped via `install.sh` symlinks | No semver, no atomic update, no version-stamped verdicts | Publish harness as a versioned plugin from a private marketplace |
| **Agent SDK** | None; lanes spawned via raw `claude -p --model` strings | No session resume/fork, no structured output, no token/cost telemetry | Replace lane spawn with a thin SDK runner; keep `verify.sh` authoritative |
| **MCP tool-search** | 4 eager stdio servers; no deferred loading | Context-window cost of eager tools; CTX-02's tool-search half unshipped | Enable deferred/tool-search loading in harness settings |
| **MCP set** | github, filesystem, supabase(`--read-only`), playwright | **No Linear MCP** despite AIT being source of truth; `@latest` floats | Add OAuth Linear HTTP MCP to both configs; pin server versions |
| **Sandboxing** | None; deny-list-only against prod | Fail-open allow-everything-except-5 is the inverted default | Native Claude Code sandbox (fs scope + egress allowlist) as default |
| **Model routing** | Documented (Opus 4.8 / Sonnet 4.6 / Haiku 4.5); now pinned in frontmatter | No live router; 1M Opus window and Haiku triage unused | Validate card label vs enum (fail closed); two-pass Haiku→Opus planner |
| **1M context tier** | Unused | No `context_tier` in `kanban-schema.json` | Add large-context card class: load whole repo, decompose less |
| **Prompt caching** | Never invoked | Fixed worker-spec prefix re-sent every spawn | Cache the invariant prefix (CLI byte-stable today; SDK breakpoint) |

## Reconciliation backlog

Prioritized bridge between the two planes. Each item is one line with its primary file target; this is the actionable index that feeds `assessment/IMPLEMENTATION_PLAN.md` (cloud-side) and the local harness. Full evidence and recommendations: [`../../assessment/ARCHITECTURE_AUDIT_2026-06.md`](../../assessment/ARCHITECTURE_AUDIT_2026-06.md).

**High**
- ✅ Gate MCP tool calls in PreToolUse (`mcp__*` namespaces for destructive DB + deploy) — `harness/claude/settings.json`, `deny-irreversibles.sh` *(landed 2026-06)*.
- Adopt native OS-level sandboxing (fs scope + egress allowlist) as default lane posture — `settings.json`, `plan.md`.
- Resolve the dual source-of-truth: make AIT canonical, demote the file board to cache — `dispatcher.md`, `kanban-schema.json`, `c4-workspace.md`, `deploy-runbook.md`.
- Ship one executable dispatcher (reads AIT, splits MCP write-back from shell spawn) — new `orchestration/scripts/`, `dispatcher.md`.
- Add the Linear MCP to the worker surface (OAuth HTTP, no hardcoded key) — `.mcp.json`, `harness/mcp.json`.
- Move lane spawn to the Claude Agent SDK (resume/fork, structured output, cost telemetry) — `dispatcher.md`, `telemetry-design.md`.
- Enable prompt caching for the invariant worker prefix — `dispatcher.md`.
- Stand up the AIT-5 roster + standing decomposition loop + honest concurrency model (roles time-multiplexed over WIP=3) — `harness/claude/agents/`, `delegation.md`, `scheduling.md`.
- Reconcile README (architecture diagram + structure tree) with the Kanban subsystem and assessment files — `README.md`.

**Medium**
- ✅ Pin explicit dated model IDs in subagent frontmatter — `planner.md`, `implementer.md`, et al. *(landed 2026-06)*; still add a Haiku-tier agent.
- Wire smoke into the deploy gate: set real `TEST` for the two `TEST=""` repos (Tier 1), then add a route-render smoke (Tier 2) — `verify.sh`, `verifier.md`, `feature_list.json`.
- Realize per-card model routing (validate label vs enum, fail closed) + add `context_tier` for 1M work — `dispatcher.md`, `kanban-schema.json`.
- Backfill `repo:*`/`model:*` labels and `blockedBy` relations on AIT-1..6 — Linear AIT board.
- Assign the status-back writer (worker posts at Stop) and make `Blocked` a first-class Linear state — `worker-spec.md`, `linear-source-of-truth.md`.
- Define board topology: FORG/HUS as upstream intake feeding AIT via a PM-agent step — `linear-source-of-truth.md`, `orchestrator-profile.md`.
- Disambiguate H3 applied-vs-proposed config status across all four docs — `config.yaml`, `config.md`, `providers.md`, `guardrails.md`.
- Propagate the M1-auth dependency note (worker lanes blocked on Claude Code CLI auth) — `worker-spec.md`, `dispatcher.md`, `environment.md`.
- Package the harness as a versioned plugin (semver, atomic update, surface-portable) — new marketplace repo, `settings.json`.

**Low**
- Reconcile `delegation.md` (single-agent) vs `orchestrator-profile.md` (planner+lanes) with a layering note — `delegation.md`.
- Standardize the skill count on the catalog's own enumeration (84) everywhere — `skills-index.md`, `README.md`, `IMPLEMENTATION_PLAN.md`.
- Standardize the memory-cap string ("2,200 chars; 2,187 used = 99%") in still-bare locations — `config.md`, `tools.md`.
- Adopt plan mode for the planner + a structured worker done-report schema — `planner.md`, `worker-spec.md`.
- Run long builds detached (background tasks) and encode build→verify→deploy as a bounded-retry workflow — `dispatcher.md`, `verify.sh`.
- ✅ Fix the stdout-cap drift (50KB → 200KB) in hand-maintained tables — `capabilities/tools.md`, `README.md` *(landed 2026-06)*.
- Add CI doc-hygiene: diff README tree / capability tables against the filesystem and `config.yaml` — new `.github/` workflow (adapt runbook-writer's `ci-docs-validate.yml`).

---

*This document is the reconciled, canonical view. Where it disagrees with a per-plane doc, this document wins until that doc is updated; the backlog above is the list of those updates.*
