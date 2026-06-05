# Hermes Autonomy & Documentation Plan

> **Owner:** Hermes lead autonomous engineer (Claude Code, Opus 4.8)
> **Workspace:** `~/dev/hermes` (virtual monorepo — root is a local meta-repo; five child repos keep their own git)
> **Started:** 2026-06-04 · **Mode:** full autonomy, no approval gates
> **Companion artifacts:** [`feature_list.json`](./feature_list.json) (backlog), `.agent/` (verdicts + audit logs), `hermes-system-map/orchestration/` (cloud orchestrator)

---

## 1. Executive summary & autonomy posture

This workspace runs a **coordinator-first autonomous-development architecture**: a cloud **Hermes** orchestrator (DeepSeek V4 Flash on a Hostinger VPS) decomposes work onto a task board and dispatches **isolated Claude Code worker lanes** (one git worktree per task) that implement, self-verify, and checkpoint against **production** repos. There is **no staging environment** by design.

Because there is no sandbox, safety comes from **infrastructure, not human gates**:

1. **Per-step auto-commit** (`PostToolUse`) — every Edit/Write creates a rollback point in the changed file's repo. Kill switch: `HERMES_AUTOCOMMIT=0`.
2. **Deny-list of irreversibles** (`PreToolUse`, exit 2) — hard-blocks the *only* five forbidden action classes (§4). Fires even under `--dangerously-skip-permissions`. Every block is logged to `.agent/blocked.log`. **Verified 54/54** (29 must-block + 25 must-allow, incl. MCP DB/deploy coverage).
3. **Advisory verifier** (`Stop`/`SubagentStop`) — runs build + typecheck + tests + smoke per repo, writes a verdict to `.agent/verifier-<repo>.json`, and is the **only** thing that gates prod deploys. It never blocks the loop.

**Posture:** full autonomy, zero approval prompts, no human-in-the-loop. The operator (Isiah) is away. The agent decides and proceeds. The three nets above bound the blast radius; everything outside the five forbidden classes is permitted without asking.

**Instruction hierarchy reconciliation:** husnafe `AGENTS.md`/`SOUL.md` ("ask before broad changes", "be careful with external actions") reflect the *default* identity. This run's master prompt — a higher-priority, explicit, durable authorization from the repo owner — scopes full autonomy to this engagement. Identity files are **preserved, not overwritten**; the autonomy override is documented as ADR-0002.

---

## 2. Current-state audit

### 2.1 Workspace harness (root `~/dev/hermes`)

| Component | Before this run | After |
|---|---|---|
| Root git | none (unversioned) | **local meta-repo** (`.gitignore` excludes child repos + protected stores) — ADR-0001 |
| `.claude/settings.json` | absent | wired: deny-list + auto-commit + verifier hooks |
| `.claude/hooks/` | absent | `deny-irreversibles.sh`, `auto-commit.sh`, `verify.sh` (all tested) |
| `.claude/skills/` | absent | 8 docs-as-code skills (§6) |
| `.claude/agents/` | absent | planner, codebase-researcher, implementer, verifier |
| `.mcp.json` | absent | lean set (GitHub, Supabase, Filesystem, Playwright) + Tool Search |
| `.harness-mem/`, `.remember/` | present (continuity state) | **untouched** (charter-protected) |

### 2.2 Per-repo

| Repo | Stack | Deploy | Tests | CI | Identity docs | Maturity |
|---|---|---|---|---|---|---|
| **husnafe** | Vite 7 · React 19 · TS 5.9 · Supabase · Stripe 20 · Sentry · vitest 4 | Vercel | vitest (+coverage, smartlists) | `ci.yml` | CLAUDE/AGENTS/SOUL/IDENTITY/HEARTBEAT/GEMINI + deep `docs/` | ★★★★★ (384 commits) |
| **forge614-next** | Next 16 · React 19 · Drizzle 0.45 · OpenNext-CF 1.14 · wrangler 4.56 | Cloudflare Workers | `test:rls` (RLS only) | `ci.yml` | none (no CLAUDE.md) | ★★★★ (75) |
| **J-and-F-Auto-Columbus** (`jf-auto-saas`) | Next 15.5 · React 19 · AWS Cognito SDK · Radix | AWS Amplify | **none** | **none** | CLAUDE/AGENTS/`harness.toml`/AUDIT | ★★★ (33) |
| **nextjs-with-supabase** (`maal-auto-saas`) | Next 16 · React 19 · Supabase SSR · Radix | (Vercel, presumed) | **none** | **none** | none | ★★ (8) — a real dealer-SaaS sibling, not a vanilla template |
| **hermes-system-map** | Markdown docs only | n/a (GitHub) | n/a | none | full orchestration design + IMPLEMENTATION_PLAN | ★★★ (13, on `claude-review`) |

### 2.3 Cloud Hermes orchestrator (from `hermes-system-map`)

- **Model:** DeepSeek V4 Flash (`api.deepseek.com`), fallback OpenAI `gpt-4o-mini` (3rd: Anthropic Haiku when keyed). 90 max tool turns, 1800s session timeout.
- **Orchestration today:** `delegate_task` (≤3 parallel, **spawn depth 1**), `cronjob` (LLM-driven / `no_agent` script / chained), **ACP subagents** (Claude Code / Codex over stdio PTY). One active cron: `build-pipeline` (hourly, queries **Linear**, delegates fixes).
- **Memory:** 2.2KB KV injected every turn (≈99% full — H1 prune planned). Session search (full-text). Telemetry layer designed (JSONL) but not yet live.
- **Guardrails:** `.app` TLD block, no env passthrough, `max_bytes` 200KB, hard-stop loop floor (5 identical failures).
- **Gap vs. master prompt:** there is no "Hermes Kanban" yet — task state lives in Linear + cron. The Kanban worker-lane model is the **target evolution** (§7).

---

## 3. Target architecture (coordinator-first)

```mermaid
C4Context
  title Hermes Coordinator-First Autonomous Development

  Person(op, "Operator (Isiah)", "Away; Telegram + occasional CLI")

  System_Boundary(cloud, "Cloud — Hostinger VPS") {
    System(hermes, "Hermes Orchestrator", "DeepSeek V4 Flash · planner/decomposer · never codes")
    SystemDb(kanban, "Hermes Kanban", "Task board: Backlog→Ready→Doing→Review→Done/Blocked · per-card repo+acceptance+model")
    System(dispatch, "Dispatcher Loop", "Pulls Ready cards · spawns one Claude Code worker per task (ACP)")
  }

  System_Boundary(local, "Local — worker lanes") {
    System(worker, "Claude Code Worker Lane", "Isolated git worktree · one task · implements + self-verifies")
    System(gates, "Deterministic Gates", "PreToolUse deny-list · PostToolUse auto-commit · Stop advisory verifier")
  }

  System_Boundary(prod, "Production") {
    System_Ext(vercel, "Vercel", "husnafe, nextjs-with-supabase")
    System_Ext(cf, "Cloudflare Workers", "forge614-next (OpenNext)")
    System_Ext(amplify, "AWS Amplify", "J-and-F-Auto-Columbus")
    SystemDb_Ext(supabase, "Supabase / Drizzle DBs", "Postgres + RLS")
  }

  Rel(op, hermes, "Mission via Telegram")
  Rel(hermes, kanban, "Decomposes mission into cards")
  Rel(dispatch, kanban, "Pulls Ready")
  Rel(dispatch, worker, "Spawns worker (model override per card)")
  Rel(worker, gates, "Every tool call passes gates")
  Rel(gates, prod, "Deploy ONLY if verifier verdict = PASS")
  Rel(worker, kanban, "Updates card status + verdict")
```

**Layer responsibilities**

| Layer | Owns | Never does |
|---|---|---|
| Hermes orchestrator | Decompose mission → cards; recurring crons; cross-repo research (`delegate_task`) | Write production code |
| Hermes Kanban | Durable task state, dependencies, model overrides, verdict history | Execute work |
| Dispatcher loop | Pull Ready → spawn one worker per card → mark Review on completion | Decide acceptance |
| Claude Code worker | Implement one task in an isolated worktree; self-verify; checkpoint | Touch >1 task; bypass gates |
| Deterministic gates | Block irreversibles; checkpoint; advise; set deploy gate | Block on advice (verifier is advisory) |

**Worker model-override policy** (per card): boilerplate/docs → `claude-haiku-4-5`; standard implementation → `claude-sonnet-4-6`; architecture/security/migration → `claude-opus-4-8`. The orchestrator (planner) stays DeepSeek V4 Flash.

---

## 4. Autonomy infrastructure spec (the five forbidden classes)

The deny-list hook (`/.claude/hooks/deny-irreversibles.sh`) hard-blocks **only** these. Everything else is allowed.

| # | Forbidden | Detection | Test coverage |
|---|---|---|---|
| 1 | `rm -rf` outside the current repo worktree (`/`, `~`, `..`, `$HOME`, abs path not under workspace) | token scan of recursive-force `rm` | ✅ 5 block / 3 allow |
| 2 | `git push --force`/`--force-with-lease` to `main`/`master`/`prod`/`production` | command + branch match | ✅ 3 block / 2 allow |
| 3 | Destructive prod SQL (`DROP TABLE/DB/SCHEMA`, `TRUNCATE`, `DELETE/UPDATE` w/o `WHERE`, `DROP COLUMN`) via psql/supabase/drizzle/prisma | SQL-verb + client match | ✅ 4 block / 3 allow |
| 4 | Delete/overwrite secrets, `.env*`, `.harness-mem/`, `.remember/` | rm/mv/`>`/Write target match | ✅ 4 block / 2 allow |
| 5 | Prod deploy/publish (`vercel --prod`, `wrangler deploy`, `amplify push`, `npm publish`) without a PASS verifier verdict | command match + `.agent/verifier-*.json` gate | ✅ 4 block |

Hook configs (`.claude/settings.json`):
- `PreToolUse` → `deny-irreversibles.sh` (matcher: `Bash|Edit|Write|MultiEdit|NotebookEdit|mcp__.*`)
- `PostToolUse` (matcher `Edit|Write|MultiEdit|NotebookEdit`) → `auto-commit.sh`
- `Stop`, `SubagentStop` → `verify.sh` (advisory; writes `.agent/verifier-<repo>.json`; never exit 2)
- `permissions.deny` mirrors classes 1–5 as defense-in-depth (allow-lists are ignored under bypass; `deny` + hooks are authoritative).
- `gitleaks` pre-push (per repo) to stop secret leaks — scaffolded; activates where `gitleaks` is installed.

---

## 5. Per-repo work breakdown

| Repo | Highest-value work |
|---|---|
| **husnafe** | Reconcile 461-line CLAUDE.md → stable rules + pointers; ADRs for Supabase-RLS / Stripe / SmartLists; C4 + ERD from `supabase_schema.sql`; OpenAPI for edge/server functions; formalize `docs/security` into PII matrix; tech-debt register from `docs/audit-findings`. |
| **forge614-next** | **Create** CLAUDE.md (none today); ADRs for OpenNext-CF + multi-tenant RLS; ERD from Drizzle schema; C4; tech-debt; wire docs-validation into existing `ci.yml`. |
| **J-and-F-Auto-Columbus** | **Add CI + a smoke test** (none today); ADRs for Amplify + Cognito; C4; security matrix (Cognito/PII); reconcile CLAUDE.md/`harness.toml` with the new deny-list. |
| **nextjs-with-supabase** | Treat as real `maal-auto-saas` dealer app: add `typecheck`+`test` scripts, CI, CLAUDE.md, ERD from Supabase, baseline ADRs. |
| **hermes-system-map** | Add `orchestration/` Kanban schema + dispatcher + worker spec + deploy runbook (§7). Render the C4 above as committed Mermaid. |

---

## 6. Documentation suite plan (docs-as-code, CI-validated)

**Generators** live as workspace skills in `.claude/skills/` (progressive disclosure, `<500` lines, scripts for deterministic logic):

| Skill | Produces | Input |
|---|---|---|
| `adr-writer` | MADR ADRs (`docs/adr/NNNN-*.md`) | a decision |
| `c4-structurizr` | `workspace.dsl` → rendered Mermaid (context/container/component) | repo model |
| `erd-generator` | Mermaid + DBML ERD | live schema (`*.sql` / Drizzle) |
| `openapi-contract` | OpenAPI 3.1 per service + integration map | routes/handlers |
| `tech-debt-register` | quantified debt table | audits, failing tests, TODOs |
| `ubiquitous-glossary` | domain term glossary | code + product docs |
| `runbook-writer` | CI/CD + incident runbooks | deploy config |
| `security-compliance-matrix` | PII/PCI matrix + threat model | data model + integrations |

**Per-repo target docs:** ADRs · C4 · ERD · OpenAPI + integration map · tech-debt register · glossary · infra topology · CI/CD runbooks · observability/IR · security & compliance · docs-by-role matrix + zero-friction onboarding · product/business docs where signal exists.

**Coverage honesty:** generators + flagship docs ship this run; thinner repos get scaffolds + a tech-debt entry naming what's stubbed. Each repo gets a GitHub Action that regenerates/validates ADR/C4/ERD/OpenAPI on PRs so docs never drift. What is scaffold vs. complete is tracked per-task in `feature_list.json` and summarized in the morning brief — never faked.

---

## 7. Hermes Kanban integration plan

Evolves today's Linear-cron `build-pipeline` into an explicit worker-lane board. Artifacts land in `hermes-system-map/orchestration/`:

- **`orchestrator-profile.md`** — DeepSeek V4 Flash planner profile (Think High, never codes), mission→card decomposition rules, reconciled with `delegation.md`/`guardrails.md`.
- **`kanban-schema.json` + seed** — columns Backlog→Ready→Doing→Review→Done/Blocked; card = `{id,title,repo,priority,model,acceptance,depends,worktree,verdict}`. File-based JSONL (consistent with the telemetry design's "no DB" principle).
- **`dispatcher.md` + `dispatcher.sh` sketch** — pull `Ready` (respecting `depends`), spawn one Claude Code worker per card via ACP into a fresh worktree, move to `Review`, record verdict. Honors the ≤3 parallel / depth-1 constraint.
- **`worker-spec.md`** — mirrors this run's posture (deny-list, auto-commit, advisory verifier, one task at a time, per-card model override).
- **`deploy-runbook.md`** — install on the Hostinger VPS, required env vars, start the dispatcher loop, rollback.

---

## 8. Risk register (1st / 2nd / 3rd-order effects)

| Change | 1st order | 2nd order | 3rd order | Mitigation |
|---|---|---|---|---|
| **Auto-commit on every edit** | Many WIP commits on `main` of prod repos | Noisy history; possible pre-commit hook friction | A bad change reaches prod faster if also auto-deployed | Deploy is gated separately on verifier PASS; history is squashable; fail-open so it never blocks |
| **Root meta-repo (`git init`)** | Root files become versioned | Risk of accidentally nesting child repos | Confusing dual-tracking | `.gitignore` excludes all 5 child repos; verified `git -C child` resolves to child's own `.git`; local-only (no remote) |
| **Hard deny-list under bypass** | Some legitimate ops blocked | Agent must find reversible alternatives | Over-tight rules stall autonomy | 54/54 test battery incl. 25 must-allow cases; blocks logged for tuning |
| **New CLAUDE.md / docs in prod repos** | New committed files | Docs drift if not regenerated | Stale docs mislead a new hire | Generators + CI validation keep docs in sync |
| **Adding CI to J&F / nextjs-with-supabase** | New workflow runs | Could fail on first run and block PRs | Red CI normalized → ignored | CI added as non-blocking advisory first; smoke-only before full gates |
| **Autonomy override of `AGENTS.md`** | Agent acts without asking | Conflicts with default identity expectations | Operator surprised by scope | Engagement-scoped, documented (ADR-0002), identity files preserved |

---

## 9. Definition of Done

- [x] `plan.md` + `feature_list.json` complete and current (36/36 tasks passing)
- [x] Root + per-repo `CLAUDE.md`, skills (8), subagents (4), hooks (3), MCP wired & committed
- [x] Autonomy infra **verified**: deny-list blocks a dummy irreversible (✅ **54/54**, live end-to-end block confirmed); auto-commit produces rollback points (✅); advisory verifier runs & gates prod deploys only (✅ per-repo PASS-only gate)
- [x] Documentation suite generated per repo + CI workflows in place (flagship fuller; thin repos scaffolded, gaps tracked in their tech-debt registers — never faked)
- [x] Hermes orchestration config + deploy runbook committed in `hermes-system-map`
- [~] Every repo still builds & tests pass — **smoke tests green** (J&F, nextjs); **full `verify.sh --full` not run on app repos** (real builds; left for a deliberate deploy decision) and **CI not yet executed** (needs a PR push — an outward action not taken unprompted)
- [x] Morning brief written (`MORNING_BRIEF.md`)

> Honest caveats: CI workflow files are correct and committed but have not run on GitHub (no push); the advisory verifier has not been run `--full` against the four app repos this session (it runs real builds/tests and is the deliberate pre-deploy step). Neither is faked — both are one operator-authorized command away.

---

## 10. Sequenced backlog

Canonical, machine-readable backlog: **[`feature_list.json`](./feature_list.json)**. Priority order: safety infra → context layer → generators/subagents → orchestration → per-repo docs → CI. `passes` flips to `true` only when `acceptance` is met — never faked, tests never weakened.

---

## Credential gaps (for the operator — non-blocking, scaffolded)

These are needed for full operation; absence does not stop the harness (affected actions are gated/blocked, not crashed):

| Credential | Used by | Where it goes |
|---|---|---|
| `GITHUB_TOKEN` | `.mcp.json` github server, lane push/PR | shell env / `/opt/data/.env` |
| `SUPABASE_ACCESS_TOKEN` | `.mcp.json` supabase (read-only) | shell env / `/opt/data/.env` |
| `ANTHROPIC_API_KEY` | Claude Code ACP workers on the VPS | `/opt/data/.env` (also resolves Hermes M1) |
| `VERCEL_TOKEN` | husnafe / nextjs-with-supabase deploys | deploy host only |
| `CLOUDFLARE_API_TOKEN` | forge614-next (wrangler/OpenNext) | deploy host only |
| AWS (Amplify GitHub app) | J-and-F deploys | Amplify console |

## Run Log

- **2026-06-04** — Recon complete (inline, after a structured-output workflow failed on read-heavy agents). Safety infra built & verified: meta-repo initialized; `deny-irreversibles.sh` **54/54** (incl. compound-command precision); `auto-commit.sh` repo-aware fail-open (checkpoint verified); `verify.sh` advisory verifier with per-repo deploy gate (no-verdict/PARTIAL/cross-repo all blocked, full PASS allows); `settings.json` wired + end-to-end live block confirmed. `plan.md` + `feature_list.json` authored. Root `CLAUDE.md` system map + `.mcp.json` + 4 subagents. 8 doc-generator skills authored via workflow (ERD parser verified: 36 tables/69 rels on husnafe). 5 Hermes orchestration artifacts in `hermes-system-map/orchestration/`. Workspace C4 rendered. Per-repo doc suites generated via per-repo workflow. **Safety lesson applied:** workflows excel at parallel generation, not strict-schema recon. *(continues as work proceeds)*
