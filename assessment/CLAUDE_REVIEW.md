# CLAUDE_REVIEW — External Holistic Review of Hermes

**Reviewer:** Claude Opus 4.7 (1M context), invoked via Claude Code CLI
**Subject:** Hermes Agent on DeepSeek V4 Flash, as documented in this repository (commit `dd1cff4`)
**Date:** 2026-05-28
**Mission:** Holistic review — orchestration, parallelism, tool utilization, workflow efficiency, self-improvement, prompts/config, reliability. Propose concrete improvements the operator can roll into the live system.

---

## How to read this document

Findings are tiered by **impact**, not effort. Within each tier, items are roughly ordered by leverage. Every finding follows the same shape:

- **Problem** — what is wrong
- **Evidence** — file/line citations from this repo
- **Why it matters** — cost in tokens, wall-clock, reliability, or capability
- **Recommendation** — the specific change
- **Files changed in this PR** — where the recommendation lands

Estimated impact uses three labels: **wall-clock** (latency for end users), **tokens** (cost per session), **reliability** (success rate / failure-mode coverage). When I can't estimate confidently I say so explicitly.

For execution sequencing and risk, see [IMPLEMENTATION_PLAN.md](./IMPLEMENTATION_PLAN.md).

---

## Executive summary

Hermes is a coherent, well-instrumented single-agent orchestrator with three clean persistence layers (memory, skills, session search) and an underused parallelism mechanism (`delegate_task`). The system's self-assessment in [FOR_REVIEW.md](./FOR_REVIEW.md) is unusually honest and largely correct — what's missing is the conversion from "should" statements to enforceable policy.

**The single highest-leverage change is reallocating responsibility between memory and skills.** Memory is at 99% capacity carrying things skills should own (build-pipeline specifics, env workarounds, project inventory). Fixing that boundary unblocks four other improvements: it frees room for telemetry hashes, it strengthens the skill catalog, it cuts ~500 wasted tokens per turn, and it makes new durable facts saveable again.

**The second-highest is converting parallel decomposition into a forcing function at task intake** — not a "should" in the workflow doc but a step before tool selection, with a 4-line independence check the agent runs before defaulting to serial. Hermes self-identifies this gap; the fix is a prompt-level intervention, not new infrastructure.

**The third is a small set of config-only safety items**: a fallback provider, raising `tool_output.max_bytes` (currently causing silent JSONDecodeError on Linear queries), and enabling the loop hard-stop. These are one-line changes with non-trivial reliability improvements.

Five **High**, four **Medium**, three **Low**. Total: 12 findings.

---

## Findings index

| # | Tier | Title | Primary impact |
|---|------|-------|----------------|
| H1 | High | Memory at 99% — formalize Memory ↔ Skills boundary, prune | tokens, reliability |
| H2 | High | No parallel-decomposition heuristic at task intake | wall-clock |
| H3 | High | Three config defaults causing silent failures and single-point-of-failure | reliability |
| H4 | High | `session_search` is reactive; convert to enforced trigger | wall-clock, tokens |
| H5 | High | No telemetry — add a lightweight JSONL feedback layer | reliability (compounding) |
| M1 | Medium | Broken Claude Code path is documented but undecided — pick a route | reliability |
| M2 | Medium | 74-skill catalog has no tier policy; 56% never loaded | tokens |
| M3 | Medium | Recurring env workarounds aren't codified as skill pitfalls | wall-clock |
| M4 | Medium | Only 1 cron job — three high-yield additions specified | reliability, capability |
| L1 | Low | README references three files that don't exist | trust |
| L2 | Low | Internal contradictions (memory cap numbers, model name) | trust |
| L3 | Low | Typos in two source-of-truth docs | trust |

---

## High-tier findings

### H1 — Memory at 99%; Memory ↔ Skills boundary is not enforced

**Problem.** [orchestration/memory.md](../orchestration/memory.md) defines a clean boundary: memory holds durable user/environment facts, skills hold procedural knowledge of 5+ steps. In practice the memory contains procedural content that already lives in the `build-pipeline` skill (orchestration system CLI, projects.yaml path, state dir, backends) and one-time fix records ("124 corrupted files"). The result: memory is 99% full and new durable facts cannot be saved.

**Evidence.**
- `orchestration/memory.md:18-29` documents the current `memory` target contents — at least three items are procedural and duplicated in skills.
- `orchestration/memory.md:53-69` documents the rules ("Procedures belong in skills"); they aren't being enforced.
- `assessment/bottlenecks.md:17-26` puts the cost at ~500 tokens/turn × 90 turns = ~45,000 wasted tokens per long session, before counting the foregone facts that should have been saved.

**Why it matters.** Memory is on the hot path — every turn pays for it. A full memory has three compounding costs: (1) token tax on every turn, (2) blocked durable-fact writes that would have reduced future steering, (3) dilution of the relevance signal in the injected context.

**Recommendation.**
1. Rewrite [orchestration/memory.md](../orchestration/memory.md) with a hard **MUST NOT** list and a one-page **Memory Write Decision Rule** the agent runs before every `memory` write.
2. Specify a target utilization of **≤50%** as a healthy steady state (leaves room for new facts without immediate pruning).
3. Document the prune-now playbook: move build-pipeline specifics fully into the `build-pipeline` skill, consolidate project inventory to one declarative line, remove one-time fix records.
4. Add a **quarterly compaction cron** (see H5/M4) that flags memory entries with no matching session_search hits in 90 days.

**Files changed in this PR.** `orchestration/memory.md` (rewritten policy + concrete prune plan).

**Expected impact.** Tokens: -500/turn average (-45k/session at 90 turns). Reliability: durable facts saveable again. Wall-clock: marginal.

---

### H2 — No parallel-decomposition heuristic at task intake

**Problem.** [assessment/FOR_REVIEW.md:30-34](./FOR_REVIEW.md) names this as the system's single largest gap, [assessment/underutilization.md:3-15](./underutilization.md) quantifies it (40–60% wall-clock reduction available on multi-repo tasks), and [workflows/standard-flow.md:78-93](../workflows/standard-flow.md) does describe parallel delegation as part of decomposition. But the decomposition step lives *inside* "EXECUTION" — by the time the agent reaches it, serial execution is already the default mental model. The standard flow has no **intake** step that explicitly forks the path before tool selection.

**Evidence.**
- `workflows/standard-flow.md:32-37` shows TASK CLASSIFICATION but the decision points are domain-classification (coding vs research vs DevOps), not independence-classification.
- `workflows/standard-flow.md:78-93` describes the parallel test but only inside "Task Decomposition" — i.e., after classification.
- `capabilities/tools.md:60-62` flags `delegate_task` as "⚠️ Underutilized" — agent-level awareness exists, agent-level forcing function does not.

**Why it matters.** This is the highest wall-clock leverage in the entire system. A 3-repo fix that takes 45 minutes serially can finish in ~15 minutes with three parallel subagents. Across a week of build-pipeline runs and ad-hoc multi-repo work, this is the largest available time saving.

**Recommendation.**
1. Insert a new step **2.5 INDEPENDENCE CHECK** between Context Assembly and Task Classification in `workflows/standard-flow.md`, with a 4-line decision rule:
   - *Different repos? → parallel*
   - *Different file trees with no overlap? → parallel*
   - *Research + implement? → parallel (research subagent + coding subagent)*
   - *Same file or sequential dependency? → serial*
2. Author a drop-in prompt fragment at `/assessment/proposed/intake-heuristic.md` the operator can paste into the live system prompt verbatim.
3. Add a single line to the agent's memory (`memory` target) once H1 frees space: `Default to delegate_task at task intake when work spans repos/file-trees; serial only if interdependent.` — converts the heuristic from documentation to injected context.

**Files changed in this PR.** `workflows/standard-flow.md`, new file `assessment/proposed/intake-heuristic.md`.

**Expected impact.** Wall-clock: -40–60% on multi-repo / multi-concern tasks (per Hermes's own estimate, which I find credible based on the workflow examples).

---

### H3 — Three config defaults are causing avoidable failures

**Problem.** Three items in [configuration/config.yaml](../configuration/config.yaml) have defaults that the bottleneck analysis already shows costing real reliability. They are each one line.

**Evidence.**
- `configuration/config.yaml:11` — `fallback_providers: []`. [configuration/config.md:14-16](../configuration/config.md) confirms: "If DeepSeek is down, no fallback provider is configured." Single point of failure for a system whose user is on Telegram expecting responsiveness.
- `configuration/config.yaml:89-92` — `tool_output.max_bytes: 50000`. [assessment/bottlenecks.md:49-55](./bottlenecks.md) documents the consequence: Linear queries silently truncated → `JSONDecodeError` → forces removing `description` from collection queries (losing real signal) or paginating extra calls.
- `configuration/config.yaml:113-121` — `hard_stop_enabled: false`. The system *warns* on tool loops but never stops. A misbehaving cron job at 03:00 can burn all 90 turns hitting the same failure. The justification — "expects agent to self-correct" — depends on the agent noticing warnings, which is exactly what loop-detection should not depend on.

**Why it matters.** Reliability compounding. Each of these is a one-line config change. Together they remove the single-provider risk, end silent data loss on the most common high-volume API (Linear), and put a floor on token waste from runaway loops.

**Recommendation.**
1. **Fallback provider.** Add a fallback (e.g., Anthropic Claude Sonnet 4.6 if `ANTHROPIC_API_KEY` becomes available, or OpenAI `gpt-4o-mini` as a cheap fallback). Document the per-fallback model so the operator can choose. Even one fallback unblocks the single-point-of-failure.
2. **`tool_output.max_bytes`.** Raise to **200000** (4×). The 50KB cap was reasonable when context windows were small; on DeepSeek V4 it's gratuitously tight given a 90-turn session can handle the marginal extra context. Document a rule of thumb: "if a tool's output regularly trips the cap, the agent should paginate before raising the cap further."
3. **`hard_stop_enabled`.** Enable, with `warn_after.exact_failure: 2` triggering hard stop at **5** identical failures. Warnings still fire at 2; stop at 5 prevents runaway. Update `configuration/config.md` to document the policy.

**Files changed in this PR.** `configuration/config.yaml`, `configuration/config.md`.

**Expected impact.** Reliability: removes single-provider failure mode; ends silent truncation on the most-used API; bounds worst-case loop cost. Tokens: positive (loop-stop prevents 90-turn burns).

---

### H4 — `session_search` is reactive; make it an enforced first step on project work

**Problem.** [capabilities/tools.md:73-76](../capabilities/tools.md) flags `session_search` as "⚠️ Underutilized — Should be first tool call when user references past work" and [orchestration/self-improvement.md:46-54](../orchestration/self-improvement.md) confirms: "Not auto-triggered." [workflows/standard-flow.md:17-18](../workflows/standard-flow.md) does include "session_search if project/topic has prior history" in Context Assembly — but it's a sub-bullet, not a forcing function, and it's gated on a self-judgment ("if … prior history") that the agent rarely makes proactively.

**Evidence.**
- `workflows/standard-flow.md:14-19` — session_search is one of four bullets, not a gate.
- `assessment/underutilization.md:17-25` documents the missed opportunities: "Deploy forge614" should auto-trigger search for Cloudflare token, account ID, build issues — instead, the agent starts from scratch.

**Why it matters.** Every re-derivation of a previously-solved problem costs full token replay. The cost compounds for the build-pipeline cron, which runs hourly and currently has no episodic memory of prior runs.

**Recommendation.**
1. Promote session_search from "if" to **"must, when"** with a concrete trigger: *If the user message names a known project (forge614, husna, husnafe, jandfauto, maalauto) or a known service (Cloudflare, Vercel, Linear, Neon, Stripe, Resend), call session_search FIRST before tool selection. Use OR between keywords (FTS5 default is AND).*
2. Add to memory once H1 frees space: `On project/service names in user message, session_search FIRST (OR-joined).`
3. Update standard-flow's Context Assembly step to elevate session_search to its own numbered sub-step (2a) with the trigger list.

**Files changed in this PR.** `workflows/standard-flow.md`.

**Expected impact.** Wall-clock: -20–40% on recurring project work (no re-derivation). Tokens: comparable savings on re-explored context. Reliability: solutions to past failures get reused instead of re-discovered.

---

### H5 — No telemetry; add a lightweight JSONL feedback layer

**Problem.** [orchestration/self-improvement.md:67-75](../orchestration/self-improvement.md) and [assessment/FOR_REVIEW.md:48-53](./FOR_REVIEW.md) both name this: no tracking of which tools succeed, which approaches work, which skills are loaded but not used, where retries happen. Without telemetry, every review is flying blind and every "self-improvement" is intuition-based.

**Why it matters.** Telemetry is the meta-improvement that compounds with every other change. With it, you can answer: did the parallel-decomposition heuristic (H2) actually cut wall-clock? Did the memory boundary (H1) free space and stay free? Did the loop hard-stop (H3) trigger? Are the "never used" skills really never used or are they used and we just don't see it?

**Recommendation: a flat-file JSONL telemetry layer that requires no new infrastructure.**
1. **Schema.** One JSONL line appended at session-end (and one mid-session if telemetry would be lost on timeout):
   ```
   {"ts": "...", "session_id": "...", "tool_calls": {<tool>: <count>}, "retries": {<tool>: <count>}, "errors": [{"tool": "...", "kind": "..."}], "skills_loaded": [...], "skills_used": [...], "delegate_task_count": N, "session_search_count": N, "memory_writes": N, "duration_s": N, "turn_count": N, "outcome": "success|partial|error"}
   ```
2. **Writer.** A new `telemetry.append(...)` helper documented in a new skill `telemetry-writer` (or as a section of the build-pipeline skill if the operator prefers fewer skills). Hermes appends one record per session to `/opt/data/telemetry/sessions.jsonl`.
3. **Rollup cron.** Weekly cron job that reads the JSONL and writes a markdown report: top failure modes, parallel-delegation rate, session_search hit rate, memory utilization trend, skills-never-loaded list. Delivered to Telegram origin chat.
4. **Review skill.** `review-telemetry` skill that the agent invokes when the operator asks "how are we doing?" or quarterly via cron — reads the latest rollup, suggests tuning.

**Files changed in this PR.** `orchestration/self-improvement.md` (replace the "Auto-Feedback Loops Not Yet Implemented" placeholder with this concrete design); new file `assessment/proposed/telemetry-design.md` (full schema + writer pattern + rollup cron spec for the operator to drop in).

**Expected impact.** Reliability (compounding): converts every future review from intuition to evidence. Cost: ~50 bytes per session × 1–2 sessions/hour = negligible disk; one small cron job for weekly rollup.

---

## Medium-tier findings

### M1 — Claude Code path is broken; pick a route

**Problem.** [assessment/FOR_REVIEW.md:54-58](./FOR_REVIEW.md) and [configuration/environment.md:36-39](../configuration/environment.md) document: `claude -p` times out on auth; `ANTHROPIC_API_KEY` not set; OAuth likely expired. This breaks the primary documented coding-subagent path (`autonomous-ai-agents/claude-code` skill, marked as "heavy use" in [capabilities/skills-index.md:18](../capabilities/skills-index.md)). The system continues to *recommend* the path while it doesn't work.

**Why it matters.** Either the skill is recommending an inaccessible tool (bad guidance) or the auth should be fixed (capability restored). Both are concrete actions; neither has been picked.

**Recommendation.** Two options, pick one and stop straddling.

- **Option A (recommended): fix the auth.** Set `ANTHROPIC_API_KEY` in `/opt/data/.env`; document key rotation in the `claude-code` skill. Restores the primary coding-subagent path. Risk: marginal — one env var.
- **Option B: deprecate the path until fixed.** Patch the `claude-code` skill with a `STATUS: broken` banner and route all coding work through `delegate_task` (Hermes-native) or `codex`. Update `capabilities/skills-index.md` usage column accordingly.

If Option B is chosen first as a stopgap, sequence to Option A within 1–2 weeks; do not let the deprecation become permanent without a deliberate decision.

**Files changed in this PR.** `capabilities/skills-index.md` (annotate Claude Code status); `workflows/deployment.md` (note temporary fallback); recommendation written here; operator chooses A or B in IMPLEMENTATION_PLAN.md.

**Expected impact.** Reliability: removes ambiguous guidance regardless of which option is chosen.

---

### M2 — 74-skill catalog has no tier policy; 56% never loaded

**Problem.** [capabilities/skills-index.md:191-203](../capabilities/skills-index.md): 42/74 skills never loaded. Many are clearly off-domain for a SaaS founder (Minecraft, Pokemon, songwriting, pixel-art, p5js, songsee, heartmula). Every session scans the full catalog for relevance — the scan cost grows linearly with skills.

**Why it matters.** Two costs: (1) per-session scan tokens (modest), (2) signal dilution in skill-matching when many catalog entries are noise. Not high-leverage alone, but compounds with H2 and H4.

**Recommendation.** Tier the catalog without deleting:

- **Active** — used in last 30 days, always available for matching.
- **Insurance** — domain-relevant, low-frequency (e.g., `webhook-subscriptions`, `notion`, `google-workspace`). Available but not surfaced in the default scan.
- **Archive** — off-domain for this instance (e.g., `minecraft-modpack-server`, `pokemon-player`). Skip scanning entirely unless the user message contains an explicit trigger keyword.

The tier metadata can live in the skill YAML frontmatter (`tier: active|insurance|archive`) or in a top-level `skills/_tiers.yaml` if the operator prefers central control. **Movement rule:** an Active skill that hasn't loaded in 60 days drops to Insurance; an Insurance skill that hasn't loaded in 180 days drops to Archive; any skill the agent uses returns to Active.

Decision criteria are documented; the operator never has to delete a skill but the agent's scan cost on session start scales with Active + Insurance, not the full catalog.

**Files changed in this PR.** `capabilities/skills-index.md` (add tier classification section with proposed assignments).

**Expected impact.** Tokens: -20–40% on session-start skill-scan. Wall-clock: small on session start.

---

### M3 — Recurring env workarounds aren't codified as skill pitfalls

**Problem.** [configuration/environment.md:34-39](../configuration/environment.md) lists `HOME/.config` EACCES, `HOME/.npm` EACCES, and `.app` TLD blocking — and these are known, recurring failure modes documented in [assessment/bottlenecks.md:86-91](./bottlenecks.md) (npm install ~70% success rate, build attempts often fail first time). The `build-pipeline` and deployment workflows know the workarounds, but they aren't documented as **pitfalls within the relevant skills** — so a fresh cron session may rediscover them.

**Why it matters.** Each rediscovery is wasted tool turns. The workaround already exists in memory ("Vercel HOME workaround"); the npm-cache and `.app`-TLD ones aren't codified consistently across the skills that would hit them.

**Recommendation.**
1. Patch the `build-pipeline` skill with a `Pitfalls` block:
   - `HOME=/tmp/<tool>-home` for any wrangler/vercel/npm invocation
   - Python `urllib.request` inside `execute_code()` for `.app` TLD targets
   - `execute_code` cannot read shell env vars — fetch via `terminal('printenv X')` or pass via prompt
2. Same block added to the `nextjs-cloudflare-deployment` skill.
3. Mirror the same content in `workflows/deployment.md` as a `Pitfalls` section (since the workflow doc and the skill content can drift, having both is intentional defense in depth).

**Files changed in this PR.** `workflows/deployment.md`, `workflows/debugging.md` (cross-reference the pitfall table).

**Expected impact.** Wall-clock: -1–3 minutes per affected build (fewer first-failure-then-fix iterations). Reliability: npm install success rate moves toward 95%.

---

### M4 — Only 1 cron job; three high-yield additions specified

**Problem.** [orchestration/scheduling.md:31](../orchestration/scheduling.md) confirms 1 active job (build-pipeline). [assessment/underutilization.md:24-35](./underutilization.md) lists candidate additions but doesn't specify them. The cron infrastructure is in place; adding jobs is a `cronjob(action='create')` call. Three additions have particularly high yield.

**Recommendation.** Specify, don't just suggest:

1. **`telemetry-rollup`** (weekly, Mon 09:00) — implements H5's rollup step. Reads `/opt/data/telemetry/sessions.jsonl`, writes markdown report, delivers to Telegram. **Watchdog mode (`no_agent: true`)** if the script does pure pandas-like aggregation — saves LLM cost.
2. **`disk-memory-monitor`** (every 30m, watchdog) — bash script: `df -h /opt/data | awk` + `free -m | awk`. Stdout empty if disk <80% and memory <80%; alert message if either threshold crossed. No LLM cost.
3. **`linear-sprint-health`** (daily, 08:30, LLM-driven) — query Linear for FORG and HUS teams: open P0/P1 count, in-progress count, blocked-issue count, oldest open. Deliver as one Telegram message.

These three specifically pay back: (1) makes H5 telemetry useful, (2) catches the build-killing disk/OOM failures before they happen, (3) gives the operator a daily standup-level signal without manually checking Linear.

Items in [assessment/underutilization.md](./underutilization.md)'s longer list (RSS monitoring, dependency updates, stale-issue cleanup) are good but lower yield — flag for later.

**Files changed in this PR.** `orchestration/scheduling.md` (add the three specs); `assessment/underutilization.md` (cross-reference these as implemented).

**Expected impact.** Reliability: closes the most common silent-failure modes (disk full, OOM). Wall-clock: daily Linear summary saves the operator ~5 min/day.

---

## Low-tier findings (doc hygiene)

### L1 — README references three files that don't exist

[README.md:99-118](../README.md) describes the repo structure with these files that aren't present:
- `workflows/decision-tree.md`
- `configuration/guardrails.md`
- `configuration/providers.md`

Each of these phantom links erodes trust in the doc as a source of truth. Two paths: (a) create the files with the content the README implies, or (b) update the README to match reality. I recommend (a) for `guardrails.md` and `providers.md` (the content is in other docs and can be split out cleanly) and (b) for `decision-tree.md` (the content is already in `workflows/standard-flow.md` under "Decision Tree — How Approaches Are Chosen").

**Files changed in this PR.** `README.md` (remove `decision-tree.md` reference); new `configuration/guardrails.md` (extracted from `config.md`); new `configuration/providers.md` (extracted from `config.md`).

---

### L2 — Internal contradictions

- Memory cap: variously "~2.2KB" (README.md, multiple files), "2,200 chars" (memory.md, config.md), "2,187 chars" (FOR_REVIEW.md), "~2,187 chars" (memory.md:21). Pick one — recommend **"2,200 characters (currently 2,187 used = 99%)"**, exact numbers, no hand-waving.
- Model name: "DeepSeek V4 Flash" (README, FOR_REVIEW), "deepseek-v4-flash" (config.yaml). Just align.

**Files changed in this PR.** Spot edits in `README.md`, `orchestration/memory.md`, `assessment/FOR_REVIEW.md`.

---

### L3 — Typos in source-of-truth docs

- `orchestration/memory.md:55` — "Worksflows" → "Workflows"
- `capabilities/untapped.md:103` — "Productivitiy" → "Productivity"

Trivial but they live in the docs an external reviewer reads first.

**Files changed in this PR.** Both lines fixed.

---

## What I deliberately did NOT propose

- **Deleting any skill.** Tiering preserves optionality; deletion is irreversible. Operator can prune Archive-tier later if they choose.
- **Increasing `max_turns` past 90.** Hermes asks if this should be raised; I'd want telemetry (H5) on actual turn-budget exhaustion rates before committing. Without data this is a guess.
- **Adopting Kanban orchestration mode.** Listed as an open question in FOR_REVIEW.md. The build-pipeline cron is already structured work; adding Kanban without a clear pain point is process for process's sake. Revisit after telemetry shows current pipeline is the bottleneck.
- **MCP server configuration.** Listed as untapped in [capabilities/untapped.md:77-85](./underutilization.md). Worthwhile but a sizable project — Linear MCP, Postgres MCP, etc. each need credentials and toolset registration. Should be its own PR, not bundled here.
- **Spawn-depth=2 nested delegation.** Tempting but introduces a coordination-collapse failure mode (subagent of subagent has no upstream context). Defer until parallel-decomposition heuristic (H2) shows that depth=1 is actually the binding constraint.

---

## What I flagged but couldn't verify

- Hermes's claim that `delegate_task` runs "inside the parent turn" and child cancellation happens on `/stop` ([orchestration/delegation.md:30-31](../orchestration/delegation.md)) — would want to confirm against actual runtime before relying on it for cron job design.
- The "Claude Code OAuth expired" diagnosis — could be a different auth failure (rate limit, organization access). Operator should verify before picking M1 Option A vs B.
- Build-pipeline success rate (~30% Cloudflare deploy per [bottlenecks.md:87](./bottlenecks.md)) — sample size unclear. Telemetry from H5 will replace this with real data within a week.

---

*End of review. See [IMPLEMENTATION_PLAN.md](./IMPLEMENTATION_PLAN.md) for sequencing, risks, and rollback notes.*

---

## Addendum — 2026-06-04: mid-2026 SOTA delta + local Claude Code harness

The original review (2026-05-28) predates the local Claude Code worker harness (`harness/` / `.claude/`). That harness has since landed and shifts several findings from "open gap" to "realized" or "moot," while a fresh SOTA scan surfaces a new tier of mid-2026 adoptions. Full evidence: [ARCHITECTURE_AUDIT_2026-06.md](./ARCHITECTURE_AUDIT_2026-06.md); reconciled target: [../docs/architecture/unified-architecture.md](../docs/architecture/unified-architecture.md).

**Findings the new local harness already REALIZES or makes moot:**

- **Deterministic gates are real and tested.** The three-hook model is wired and live: `deny-irreversibles.sh` (PreToolUse, **54/54** battery — 42 core five-irreversibles + 12 MCP-coverage cases, superseding the 35/35 once claimed), `auto-commit.sh` (PostToolUse checkpoints), `verify.sh` (Stop/SubagentStop). The five-irreversibles deny-list is genuinely well-built (per-segment shlex tokenization, fail-open, `.agent/blocked.log`) and should stay — it is the standout, not a gap.
- **The verifier is a real prod-deploy gate, not advisory-only.** `verify.sh` is the *sole* deploy gate; the portable-timeout fix (`timeout→gtimeout→unbounded`) un-pinned it from stock-macOS false-FAILs, and the lint-advisory split is confirmed live (`verifier-forge614-next.json`: `lint:fail` yet `verdict:PASS`). Class-5 (no deploy without exact PASS) is now enforced in code.
- **Isolated worktrees per task are the live execution model.** Worker lanes run in per-task git worktrees with `auto-commit` rollback points — the "one task, isolated branch" design is implemented, not aspirational.
- **Linear "AIT" supersedes the file-based kanban as the control plane.** `linear-source-of-truth.md` declares Linear AIT canonical and demotes `board.jsonl`/`kanban-schema.json` to an offline fallback cache; AIT-1 was actually driven to Done. (Caveat: the supersession is real but only half-propagated — see new work below.)

**NEW mid-2026 SOTA adoptions recommended (per the verified findings):**

- **Close the MCP blind spot (high).** The PreToolUse matcher was `Bash|Edit|Write|MultiEdit|NotebookEdit` only, so a destructive Supabase-MCP query or a Vercel/Cloudflare/Amplify-MCP deploy bypassed every gate. Add an `mcp__.*` PreToolUse entry, branch on `tool_name` for class-3 SQL (`tool_input.query/sql`) and class-5 deploy gating, mirror in `permissions.deny`, regression-cover in `_run_tests.py`. **→ Landed 2026-06.**
- **Adopt native OS-level sandboxing as the default posture (high).** Demote the deny-list from sole control to defense-in-depth: enable CC's bash+filesystem isolation (workspace as only writable root, per-lane network egress allowlist excluding prod control planes) so Bash defaults deny-by-default.
- **Move worker lanes onto the Claude Agent SDK (high).** Replace raw `claude -p --model` string-templating with a thin SDK runner to unlock session resume/fork (retry-on-FAIL), streamed structured output, and per-lane token/cost telemetry (no cost fields exist today); keep the deny-list and `verify.sh` PASS gate authoritative.
- **Turn on prompt caching + heterogeneous model routing (high).** Mark the invariant worker-spec/five-irreversibles prefix as a cache breakpoint; wire real per-card routing validated against the kanban enum; pin dated model IDs (Opus 4.8 / Sonnet 4.6 / Haiku 4.5) in subagent frontmatter (**→ landed**); add a Haiku two-pass planner and a `context_tier` for 1M-window whole-repo cards.
- **Make the AIT seam executable, not documentation (high).** Add the Linear MCP to `.mcp.json` (HTTP/OAuth, no hardcoded key), ship one tested dispatcher that reads/writes AIT and splits the MCP write-back from the shell spawn, backfill `repo:*`/`model:*` labels and `blockedBy` relations, add a first-class `Blocked` state, assign the status-back writer.
- **Implement the real smoke check, distribute as a plugin, use background tasks (medium/low).** Wire the existing structural smoke into `verify.sh` for both dealer repos, then add a route-render smoke; package the harness as a semver'd plugin/marketplace bundle for cross-surface portability + version provenance; run long builds detached and encode build→verify→deploy as a bounded-retry workflow; adopt tool-search/deferred loading so MCP sprawl doesn't eat the context budget.

For the reconciled target picture, see [../docs/architecture/unified-architecture.md](../docs/architecture/unified-architecture.md).
