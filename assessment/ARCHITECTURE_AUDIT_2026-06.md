# Architecture Audit — 2026-06 (Hermes + Claude Code, unified)

**Method.** A 4-lane audit-and-verify workflow (Claude Opus 4.8) over both planes: the
local Claude Code harness (`harness/` / `~/dev/hermes/.claude`) and the cloud Hermes
orchestrator docs (this repo), plus the integration seam (cloud ↔ Linear AIT ↔ local) and
a mid-2026 SOTA delta. **30 raw findings → 26 confirmed** after an adversarial verification
pass that re-read each cited file and dropped or corrected unsupported claims (it caught a
mis-count — 84 skills, not 74 — corrected the sandbox remedy, and blocked rewriting live
memory numbers). Companion: [`CLAUDE_REVIEW.md`](./CLAUDE_REVIEW.md) (the 2026-05-28 review
this extends) and [`../docs/architecture/unified-architecture.md`](../docs/architecture/unified-architecture.md)
(the reconciled target). Date: **2026-06-04**.

Severity: 🔴 high · 🟡 medium · 🟢 low.

---

## A. Local Claude Code harness (`.claude/` → `harness/`)

### A1 🔴 Deny-list & deploy gate are blind to MCP tool calls — the largest hole in the safety model
**Evidence:** `.claude/settings.json:5` (matcher `Bash|Edit|Write|MultiEdit|NotebookEdit`) and `.mcp.json` (supabase server).
**Recommendation:** Add MCP-namespace coverage to the PreToolUse gate; do not rely on the Supabase `--read-only` flag as the sole class-3 control. (1) Add a second PreToolUse entry with matcher `mcp__.*` → `deny-irreversibles.sh`; branch on `tool_name`: for `mcp__.*[Ss]upabase.*`/`*d1*`/`*prisma*migrate*` parse `tool_input.query|sql|statement` and apply the existing class-3 destructive-SQL patterns; for deploy tools (`deploy_to_vercel`, Cloudflare/Amplify deploy MCP) apply the class-5 PASS gate, resolving the target repo from `tool_input` not a shell string. (2) Mirror in `permissions.deny` (allow-lists are ignored under bypass). (3) Extend `_run_tests.py` to feed `tool_name="mcp__…"` + a `query` key. (4) Fix the `plan.md` matcher drift (documented `"*"` vs the real value). (5) Note deploy MCP tools are *ambient* (not in `.mcp.json`) — gate by tool-name namespace, which catches ambient tools.
**SOTA:** Mid-2026 CC ships first-class MCP deploy tools and tool-search auto-loading hundreds of deferred tools; an irreversibles gate that only watches Bash is structurally incomplete. **→ Landed 2026-06** (see `deny-irreversibles.sh` §6 + the MCP test cases).

### A2 🔴 No sandboxing / isolation primitives despite an explicitly sandbox-free design
**Evidence:** `plan.md:14` ("Because there is no sandbox, safety comes from infrastructure").
**Recommendation:** Adopt Claude Code's native local sandbox for worker lanes as the default, with the 5-item deny-list demoted to defense-in-depth. Enable bash+filesystem isolation (workspace as only writable root) + a network egress allowlist (npm, github, the repos' CI/build endpoints; exclude prod control planes so an un-gated Bash/MCP path can't reach them out-of-band). Keep `deny-irreversibles.sh` as a second layer. Acknowledge existing partial mitigations (Supabase MCP is `--read-only`; filesystem MCP is workspace-scoped); scope the GitHub MCP PAT least-privilege. Correct the remedy: the right primitive is the **native CC sandbox**, not the `vercel:vercel-sandbox`/`cloudflare:sandbox-sdk` skills (those sandbox cloud deploy runtimes). Update `plan.md:14` once on.
**SOTA:** By mid-2026 CC has native sandboxing (fs + network) and the Agent SDK exposes sandboxed sub-sessions; a fail-open allow-everything-except-5 model is the inverted default vs deny-by-default sandboxes.

### A3 🟡 Subagent model pins use bare aliases, not explicit mid-2026 tiers
**Evidence:** `agents/planner.md:5` (`model: opus`), `agents/implementer.md:5` (`model: sonnet`).
**Recommendation:** Pin dated IDs to prevent silent drift across a fleet: `planner.md → claude-opus-4-8`; implementer/researcher/verifier → `claude-sonnet-4-6`. Add a Haiku-tier agent (`docs`/`boilerplate`, `claude-haiku-4-5`) since "haiku" appears in zero agents despite being a mandated tier. Confirm the runtime resolves literal IDs (CC also accepts bare aliases + `inherit`); if not guaranteed, keep `plan.md` as source-of-truth and aliases as documented fallback.
**SOTA:** Best practice pins exact IDs per subagent to bound drift and spend across dozens of always-on lanes. **→ Dated IDs landed 2026-06; Haiku agent still open.**

### A4 🟡 `verify.sh` does not implement the "smoke" check the verifier agent + SAF-04 claim
**Evidence:** `hooks/verify.sh:81` (loops typecheck:build:test only) vs `agents/verifier.md:14`, `feature_list.json:40`.
**Recommendation:** **Tier 1 (cheap, now):** set `TEST="npm test"` (or `node --test tests/smoke.test.mjs`) for `J-and-F-Auto-Columbus` and `nextjs-with-supabase` (currently `TEST=""`), so the gating loop runs the existing structural smoke instead of recording `"test":"skipped"` and still emitting PASS. **Tier 2 (follow-up):** the existing smoke is file-existence only — add a real route-render/app-start smoke (headless Playwright/chrome-devtools MCP) as a distinct gating entry, matching `verifier.md:14`. Either way reconcile the contract: a build that compiles but crashes at runtime can today earn a deploy-unlocking PASS.
**SOTA:** SOTA verifier loops include a runtime smoke precisely because typecheck+build pass on apps that crash on boot.

---

## B. Cloud Hermes orchestrator docs (this repo)

### B1 🔴 README/`delegation.md` describe a single-agent architecture; the Kanban planner/dispatcher/worker-lane subsystem is never reconciled
**Evidence:** `orchestration/delegation.md:5` vs `orchestrator-profile.md:6`, `README.md:25-81`.
**Recommendation:** (a) Add a layering note to `delegation.md` (and tighten `orchestrator-profile.md:1-6`): cloud Hermes = planner that emits cards, never writes prod code; CC worker lanes = executors in isolated worktrees. Scope the "core agent writes code" vs "planner never writes prod code" statements to their layer. (b) Update the README architecture diagram + structure tree to add the board, dispatcher loop, worker lanes, and the new orchestration files. (c) Reference `docs/architecture/c4-workspace.md` from the README (currently referenced nowhere). Docs-only, zero prod risk.

### B2 🔴 README structure tree omits the entire orchestration + assessment + harness file set
**Evidence:** `README.md:94-123`.
**Recommendation:** Regenerate the structure block from the actual tree: add `orchestration/{orchestrator-profile,dispatcher,worker-spec,kanban-schema,deploy-runbook,linear-source-of-truth}`, a `docs/` node (`architecture/c4-workspace.md`, `architecture/unified-architecture.md`), `assessment/{CLAUDE_REVIEW,IMPLEMENTATION_PLAN,ARCHITECTURE_AUDIT_2026-06}` + `assessment/proposed/`, and the new `harness/` tree. Add a CI doc-hygiene check that diffs the README tree against `git ls-files` (adapt runbook-writer's `ci-docs-validate.yml`).

### B3 🟡 `capabilities/tools.md` + README carry pre-fix stdout cap (50KB) contradicting updated config
**Evidence:** `capabilities/tools.md:13,20` and `README.md:140`.
**Recommendation:** Change "50KB stdout cap" → "200KB stdout cap (`config.yaml: tool_output.max_bytes`, raised under H3)" at `tools.md:13,20` and `README.md:140`. **Leave memory numbers (99%/2,187) AS-IS** — they are current live state; rewriting to the ≤50% H1 target would falsely imply the prune is done. Generate these tables from `config.yaml` or CI-diff them. **→ stdout-cap fix landed 2026-06.**

### B4 🟡 H3 config values presented as live but hedged "schema inferred / confirm"; applied-vs-proposed is ambiguous across 4 docs
**Evidence:** `config.yaml:12-14,140-142`, `config.md:12-13` vs `providers.md:15`, `guardrails.md:12`, `orchestrator-profile.md:36`.
**Recommendation:** Pick one source of truth. If NOT applied: add a status banner ("H3 fallback/max_bytes=200000/hard_stop are PROPOSED — not applied to live `/opt/data/config.yaml`; see IMPLEMENTATION_PLAN Phase 2") and hedge `orchestrator-profile.md:36`. If applied: remove the "confirm against live schema" caveats and mark Phase 2 done. Don't edit `config.yaml` in isolation — `providers.md`/`guardrails.md`/`orchestrator-profile.md` still claim the values are live.

### B5 🟢 Skill-count inconsistent: "60+ / 25 categories" headline vs 74-skill / 42-never table
**Evidence:** `skills-index.md:1,201-203`, `README.md:5,144`.
**Recommendation:** Standardize on the catalog's own enumeration: **84** (independently verified — 84 rows at `skills-index.md:15-189`; Active 33 / Insurance 17 / Archive 34 sums to 84). Fix the "Total: 74" row and re-derive "56% never used" against 84; replace every "60+" with "84"; update `IMPLEMENTATION_PLAN.md:177,183`, `FOR_REVIEW.md:62`, `CLAUDE_REVIEW.md:50,195,197`. Do NOT adopt the finding's "standardize on 74" — 74 is wrong.

### B6 🟡 M1 (Claude Code path broken) is annotated broken but is the *primary executor* in the new worker-spec/dispatcher model
**Evidence:** `orchestration/worker-spec.md:1-23` vs `environment.md:39`.
**Recommendation:** Propagate the dependency note `deploy-runbook.md:13` already established: add to `worker-spec.md` that the lane executor is `claude -p` (ACP) requiring authenticated CC CLI, blocked on M1; add a dispatcher precondition note; reverse-link from `environment.md:39` and `skills-index.md:18`. Cite `deploy-runbook.md` as canonical to avoid a 4th drift point.

### B7 🟢 L2 memory-cap phrasing only partially standardized
**Evidence:** `config.md:147`, `README.md:21,144`.
**Recommendation:** Apply the canonical "2,200 characters (currently 2,187 used = 99%)" to still-bare spots (`config.md:147`, `tools.md:79-82`). Do NOT fold in the "≤50% H1 target" — that's a separate fact living correctly at `memory.md:79`/`guardrails.md:14`.

---

## C. Integration seam (cloud ↔ Linear AIT ↔ local lanes)

### C1 🔴 Dual, contradictory source of truth (Linear AIT vs file-based kanban) — the central seam defect
**Evidence:** `linear-source-of-truth.md:6-8` vs `dispatcher.md:3,44`, `orchestrator-profile.md:14`, `c4-workspace.md:16,53`, `deploy-runbook.md:38-40`.
**Recommendation:** Adopt Linear AIT as the single durable control plane; demote the file board to a stateless local mirror (tracked as AIT-4). (1) Rewrite `dispatcher.md` to read/write Linear states via `mcp__claude_ai_Linear__*`; if `board.jsonl` is kept, define it as a derived cache synced from Linear at tick start (Linear wins on conflict). (2) `orchestrator-profile.md:14,41` — planner emits Linear issues, not kanban cards. (3) `deploy-runbook.md:38-40` — replace the board.jsonl seed with Linear verification; add the Linear-MCP credential to the env table. (4) `c4-workspace.md` — rename `SystemDb(kanban)` → "Linear AIT"; redraw rels; show board.jsonl as a local mirror. (5) `kanban-schema.json:3-4` — re-title as "offline fallback cache schema." Unify the column vocabulary (Backlog/Todo/In Progress/In Review/Done vs Backlog/Ready/Doing/Review/Done/Blocked) and map Blocked/Ready explicitly.
**SOTA:** The dominant mid-2026 pattern for always-on fleets is a single external tracker as durable control plane with the local harness as a stateless executor; two boards is exactly the split-brain SOTA designs out.

### C2 🔴 Dispatcher is vaporware — no executable loop bridges AIT → worker lanes
**Evidence:** `dispatcher.md:39-58` (sketch only); no `dispatcher.sh`; `/opt/data/kanban` absent.
**Recommendation:** Ship one tested dispatcher under `orchestration/scripts/` that reads **AIT** (not board.jsonl): promote `Backlog→Todo` when `blockedBy` all Done, capacity = WIP − count(In Progress), per Todo set In Progress + `git worktree add lane/<id>` + spawn `claude -p` (cwd=worktree, per-card model), then `verify.sh <repo> --full`, post verdict comment, move to In Review. Because a `no_agent` shell cron can't call the Linear MCP (OAuth), split: a thin Linear client handles list/transition/comment (use a freshly-rotated server token — the exposed `LINEAR_API_KEY` must be rotated), worktree-spawn + verify stay shell. Resolve the `dispatcher.md` vs `linear-source-of-truth.md` vs `deploy-runbook.md` contradiction; generate the docs' loop pseudocode FROM the script (or CI-check parity). Track under AIT-4.

### C3 🔴 Local worker surface has no path to the source of truth (no Linear MCP)
**Evidence:** `.mcp.json` (github, filesystem, supabase, playwright — no linear) vs `linear-source-of-truth.md:19`.
**Recommendation:** Add a Linear MCP server to BOTH `.mcp.json` and the mirror `harness/mcp.json`. Use the streamable-HTTP transport (`"linear-server": {"type":"http","url":"https://mcp.linear.app/mcp"}`) — OAuth-on-first-use, no `LINEAR_API_KEY`, satisfying the rotation warning. Don't rely on the project-scoped `~/.claude.json` `linear-server` entry (scoped to a husnafe path). Confirm by listing servers from a lane and calling `list_issue_statuses` for team AIT.
**SOTA:** Mid-2026 multi-surface setups treat the tracker MCP as first-class on every surface; omitting it on the executor breaks read-your-writes.

### C4 🟡 Card→Linear field mapping unimplemented (no labels, no blockedBy on live issues)
**Evidence:** `linear-source-of-truth.md:22-32` vs live AIT (all `labels:[]`; AIT-2↔AIT-1 only in prose).
**Recommendation:** Create `repo:*` labels (the kanban enum: husnafe, forge614-next, J-and-F-Auto-Columbus, nextjs-with-supabase, hermes-system-map) and `model:haiku|sonnet|opus`. Require planner/PM to set both at issue creation. Bridge the data path: the dispatcher reads `.repo`/`.model` from card JSON today and does NOT read Linear labels — add a translation step or query labels directly. Set real `blocks/blockedBy` for AIT-1↔AIT-2 and backfill AIT-1..6.

### C5 🟡 Status-back-to-AIT writer unassigned; "Blocked" lost in the Linear mapping
**Evidence:** `linear-source-of-truth.md:42-50` (no_agent loop must call MCP); `kanban-schema.json:5,12` (first-class Blocked) vs AIT (no Blocked state).
**Recommendation:** (1) Assign write-back to an LLM-capable actor: preferred — the worker posts its own verdict comment + transition at Stop (it already runs verify.sh), keeping the dispatcher token-free; or split a thin LLM "reaper" step. Delete the "(left to the producer)" punt and the "no_agent (no token cost)" framing — they describe an impossible actor. (2) Add a `Blocked` workflow state (or reserved `blocked` label) so deny-list/cred/3-fail blocks stay machine-queryable; point `linear-sprint-health` at it. (AIT has no Blocked state today — genuine Linear config change.)

### C6 🟡 Producer/team/naming fragmentation: build-pipeline targets FORG/HUS, not AIT
**Evidence:** `scheduling.md:26,139` (teams FORG, HUS) vs `orchestrator-profile.md:41`, `linear-source-of-truth.md:1` (AIT).
**Recommendation:** Define the canonical topology in `linear-source-of-truth.md`: state whether FORG/HUS are product-intake teams feeding the AIT execution lane (recommended, tie to AIT-5: product issue → PM-agent decomposes → AIT execution issue with `repo:` labels → dispatcher pulls AIT only) or are deprecated. Repoint the feeder crons. Keep one execution lane (AIT) + per-repo labels as the only naming axes; treat FORG/HUS strictly as upstream intake.

### C7 🔴 The "always-on company" (AIT-5) has no roster, no continuous loop, no concurrency model beyond WIP=3
**Evidence:** `.claude/agents/` (only planner, researcher, implementer, verifier) vs AIT-5 ("PM/EM/SWE/Reviewer/SRE … dozens"), `dispatcher.md:33` (WIP=3).
**Recommendation:** Make AIT-5 runnable. (1) ROSTER — add role agents layered on the 4 stage agents: `product-manager` (goal → AIT issues w/ verifiable acceptance), `eng-manager` (sequences by blockedBy, sets labels, watches WIP/Blocked), `reviewer` (PR gate; can invoke the global code-review skill), `sre` (deploy health + the disk-memory-monitor watchdog, which must be created). (2) CONCURRENCY — write down that "company" = many ROLES time-multiplexed through a depth-1, WIP=3 fleet, citing the true ceilings (WIP=3; ≤3 delegate_task + spawn-depth-1); if >3 concurrency is wanted, specify multi-host fan-out. (3) STANDING DRIVER — a cron that keeps PM/EM producing/sequencing AIT issues (nothing re-runs decomposition today; the only standing producer targets FORG/HUS).

---

## D. Mid-2026 SOTA delta

### D1 🔴 Worker lanes use raw `claude -p`, not the Claude Agent SDK — no resume/fork, no structured output, no cost telemetry
**Evidence:** `dispatcher.md:39-60`.
**Recommendation:** Replace the raw `claude -p "$spec" --model $m` spawn with a thin SDK runner (`lane-runner.{ts,py}`) per card; keep `dispatcher.sh` as the `no_agent` cron trigger that selects cards + creates worktrees. Unlocks: (1) session resume/fork → concrete retry on verifier FAIL; (2) typed streamed result/usage events the dispatcher reads directly (complement, not replace, the out-of-band `verify.sh` PASS gate — today the dispatcher re-runs verify.sh, doesn't scrape stdout); (3) per-turn token/cost — extend the session-level telemetry schema (which has NO token/cost fields) with `input_tokens/output_tokens/cost_usd/card_id` per lane. Inject permissions/hooks programmatically per lane. Deny-list + verify.sh PASS gate stay authoritative.
**SOTA:** The Agent SDK is the standard substrate for orchestrator-spawns-headless-coding-agents; `claude -p` string-templating is what it replaced.

### D2 🟡 Per-task model routing + tiers documented but not wired; Opus 4.8 1M window unused
**Evidence:** `worker-spec.md:34`.
**Recommendation:** (1) When `dispatcher.sh` becomes real, the `--model "$model"` pass-through already honors the card label — so the gap is validating the label against the kanban enum and failing closed, not "wiring a tier map." (2) Don't put "Haiku for the dispatcher" (it's no-LLM); the cheap-triage target is the **planner** (`model: opus`) → two-pass: Haiku 4.5 backlog triage/sizing, escalate to Opus for hard decomposition. (3) Docs already use dated IDs; the real ID gap is adding the 1M-context Opus variant as a distinct tier. (4) New + valuable: add a `context_tier` to `kanban-schema.json` so a whole-repo "large-refactor" card loads the repo into the 1M window rather than being decomposed into tiny cards.
**SOTA:** Routing is heterogeneous-by-default; the 1M tier changes decomposition strategy — decompose less, load more.

### D3 🔴 Prompt caching never used despite a large, fixed, repeated worker-spec/charter prefix per spawn
**Evidence:** `dispatcher.md:54`.
**Recommendation:** Cache the invariant worker prefix (worker-spec contract + the five-irreversibles text). **SDK path:** mark stable blocks `cache_control:{type:"ephemeral"}`, order prompt `[invariant prefix][per-card delta]`, breakpoint at end of prefix. **CLI path (in use):** `claude -p` already puts worker-spec first + appends `\n\nCARD:\n$card` last, so the prefix is byte-stable — verify the installed CLI/model enables automatic prompt caching on the spawn path; if not, that's the concrete argument to migrate to the Agent SDK. Do NOT claim root/repo CLAUDE.md is part of the cached prefix — those load from worktree project context, not the dispatcher's prompt string. Pair with telemetry so cache-hit-rate is measured.
**SOTA:** Prompt caching is table-stakes for high-fan-out fleets; fixed worker contract + per-card delta is the canonical cache-friendly shape.

### D4 🟡 No plugins + marketplace packaging to distribute the harness across surfaces
**Evidence:** `.claude/settings.json:1-55`.
**Recommendation:** The harness already has a canonical source (`harness/`) + `install.sh` symlink/copy — so the gap is versioned, atomically-updatable, machine-portable packaging, not "no central source." Publish as a CC plugin (`.claude-plugin/plugin.json` bundling the 3 hooks, 4 subagents, 8 skills, lean MCP) from a private marketplace; install on both MacBook + orchestrator host via one marketplace reference. Wins over install.sh: semver (verdicts can record "graded by harness vX.Y.Z"), atomic `/plugin update`, deny-list+verifier ship as one non-drifting unit. The real cross-cutting problem is MACHINE/SURFACE portability (MacBook vs Hostinger), not per-worktree duplication. The `/dispatch + /verify` command set doesn't exist yet — scope as net-new plugin commands.
**SOTA:** Plugins + marketplaces are the mid-2026 mechanism for sharing one opinionated harness across many repos/machines/agents.

### D5 🟡 MCP set is 4 stdio servers, no tool-search/deferred loading, missing Linear server
**Evidence:** `.mcp.json:1-26`.
**Recommendation:** (1) Wire the Linear MCP into the worker config (see C3) — the local-worker counterpart to the backlogged cloud-orchestrator Linear MCP item; don't double-count. (2) Adopt tool-search/deferred loading — a CC **client/settings** capability, not an `.mcp.json` field; reframe as "CTX-02's tool-search half is unshipped" (CTX-02 is marked `passes:true` but its acceptance omits tool-search). (3) Pin server versions: supabase + playwright float on `@latest`, github is unversioned — pin all three for reproducible lane tool surfaces.
**SOTA:** Tool-search/deferred loading is the mid-2026 answer to MCP tool-sprawl eating the context window (this very session surfaced 200+ deferred tools by name only).

### D6 🟡 No OS-level sandboxing / allow-list — safety is a deny-only blocklist of 5 actions (overlaps A2)
**Evidence:** `plan.md:12-20`.
**Recommendation:** Keep the five-irreversibles deny-list (genuinely good — now **54/54**: 42 core + 12 MCP cases; the stale "35/35" at `plan.md:17,181` is corrected). Add an independent OS-level layer: (1) scope each lane's filesystem to its worktree (no access to sibling repos or `.harness-mem/`/`.remember/`); (2) per-lane network egress allowlist; (3) a `permissions.allow` list for common safe Bash/MCP calls so the harness shifts toward "permit known-safe, isolate the rest." Defense-in-depth — converts the deny-list from sole control to one of two layers. Scope to the LOCAL lanes (the cloud orchestrator has its own Docker caps).

### D7 🟢 Plan mode + output styles unused
**Evidence:** `agents/planner.md:1-23`.
**Recommendation:** (1) Adopt plan mode for the planner — read-only is already enforced via its tools allowlist, so plan mode's value is the explicit accept-plan approval boundary the dispatcher/operator consumes as a gate before any lane spawns; replace the prose "produce a plan as your final message" with a plan-mode handoff. (2) Do NOT touch verifier verdicts (already machine-readable JSON). The real gap is the worker's free-text done-report (`worker-spec.md:31`) — define a small structured schema (`{card_id, status, files_changed[], verdict_ref, follow_ups[], blocker?}`) so the dispatcher's reap-Review step parses a stable shape.

### D8 🟢 Background tasks / workflows unused — lanes block on multi-minute builds
**Evidence:** `workflows/standard-flow.md:196-198`.
**Recommendation:** (1) Run long build/test steps detached (Bash `run_in_background`, re-invoked on completion) so verify.sh's synchronous `timeout 600` and the dispatcher's inline `&& verify.sh --full` don't pin the turn. (2) Encode the lane (build → `--full` verify → PASS-gated deploy) as an explicit workflow/state machine with bounded retries, replacing the inline `&&` chain + prose deploy-gate rules. Keep invariants: verifier advisory (exit 0), `--full` PASS the sole deploy gate, Stop-hook pulse debounced.

---

*26 of 30 raw findings, post-adversarial-verification. The reconciled target picture and the prioritized one-line backlog are in [`../docs/architecture/unified-architecture.md`](../docs/architecture/unified-architecture.md).*
