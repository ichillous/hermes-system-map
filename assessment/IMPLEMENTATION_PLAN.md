# Implementation Plan — Rolling CLAUDE_REVIEW Changes into Live Hermes

**Audience:** the operator of the live Hermes instance.
**Companion:** [CLAUDE_REVIEW.md](./CLAUDE_REVIEW.md) (the findings).
**Branch this came from:** `claude-review`.
**Reading order:** straight through, top to bottom. Phases are sequenced for risk (lowest first) and dependency (later phases depend on earlier ones).

---

## Reading the phases

Each phase has the same shape:

- **What ships** — the concrete changes
- **Where it lands in live Hermes** — which file/config/runtime surface
- **Risk** — what could break, scored: 🟢 nothing in production / 🟡 single subsystem / 🔴 system-wide
- **Verification** — how you know it worked (telemetry where available, manual check otherwise)
- **Rollback** — exact steps to undo

**Go/no-go gates** appear between phases. Don't skip ahead if a gate is open.

---

## Phase 0 — Pre-flight (zero risk)

**What:** Operator reads [CLAUDE_REVIEW.md](./CLAUDE_REVIEW.md), challenges anything that doesn't ring true. Stops here if any finding is wrong about the live system (this repo is a snapshot — reality may have moved).

**Verification:** Operator has formed an opinion on which findings to apply now vs. defer. Any flagged-but-unverified items in [CLAUDE_REVIEW.md §"What I flagged but couldn't verify"](./CLAUDE_REVIEW.md#what-i-flagged-but-couldnt-verify) have been spot-checked.

---

## Phase 1 — Documentation-only changes (🟢 zero production risk)

Merge the `claude-review` branch to `master`. None of this affects the live system; it's the doc repo updating itself.

**What ships:**
- `assessment/CLAUDE_REVIEW.md` — the findings doc
- `assessment/IMPLEMENTATION_PLAN.md` — this doc
- `assessment/proposed/intake-heuristic.md` — drop-in for Phase 3
- `assessment/proposed/telemetry-design.md` — drop-in for Phase 6
- L1: `configuration/providers.md`, `configuration/guardrails.md` (new files extracted from `config.md`)
- L2: memory cap & model name standardized across 6 files
- L3: typo fixes
- M1 annotation in `skills-index.md` and `workflows/deployment.md`

**Where it lands:** GitHub repo only. No live-system impact.

**Risk:** 🟢 none.

**Verification:** Merge succeeds; README structure block links resolve.

**Rollback:** Revert the merge.

---

### 🚦 Gate 1 — proceed to live changes only when you're ready to roll multiple updates

---

## Phase 2 — H3 config one-liners (🟡 single subsystem; reversible)

The three smallest production-touching changes. Do these together — they're all one-line edits to the same file in the live system.

### 2A. `fallback_providers` — add OpenAI gpt-4o-mini

**What:** populate `fallback_providers` in the live `config.yaml` per the [configuration/providers.md](../configuration/providers.md) spec.

**Where it lands:** `/opt/data/config.yaml` (per [README.md Quick Start](../README.md#quick-start-for-this-instance)).

**Pre-req:** `OPENAI_API_KEY` available in `/opt/data/.env`. If not set:
```
echo "OPENAI_API_KEY=sk-..." >> /opt/data/.env
```

**Risk:** 🟡 if the schema differs from what I inferred (`provider`/`model`/`base_url`/`api_key_env`), Hermes may fail to load config. **Operator must confirm against the live Hermes provider config schema before editing.** If unsure, apply with one fallback first and watch the boot log.

**Verification:** Restart Hermes. Check the boot log for "fallback provider registered" or equivalent. Force a DeepSeek failure (set `DEEPSEEK_API_KEY` to garbage temporarily) — Hermes should fall back to OpenAI rather than erroring out. Restore the key.

**Rollback:** Set `fallback_providers: []` and restart. Single line.

### 2B. `tool_output.max_bytes`: 50000 → 200000

**What:** change the value in `/opt/data/config.yaml`.

**Risk:** 🟢 only effect is larger tool outputs allowed; no API contract change.

**Verification:** Run a Linear collection query that previously truncated. Confirm full JSON parses without `JSONDecodeError`.

**Rollback:** Restore the old value.

### 2C. `hard_stop_enabled`: false → true + `stop_after` thresholds

**What:** edit `tool_loop_guardrails` in `/opt/data/config.yaml`.

**Risk:** 🟡 if the live system doesn't support the `stop_after` schema, the change may be a no-op (acceptable) or may error on config load (must be ruled out). Confirm by reading the live guardrails implementation before applying.

**Verification:** Telemetry KPI `hard_stop_triggered` (Phase 6) — should show occasional fires (not zero, not >5% of sessions). For an immediate check, intentionally write a script that fails 6 times in a row inside `execute_code` and confirm the loop is stopped rather than burning all 90 turns.

**Rollback:** Set `hard_stop_enabled: false`; the `stop_after` section is then ignored.

### Phase 2 commit & verification

After all three, **bounce Hermes** and run one normal interactive session to confirm boot succeeded.

---

### 🚦 Gate 2 — config holds for 48 hours, no boot/loading errors

---

## Phase 3 — H2 + H4 intake protocol (🟡 prompt-level; reversible)

**What:** add the intake protocol (Gate 1 recall + Gate 2 independence) to the live Hermes system prompt. Source: [/assessment/proposed/intake-heuristic.md](./proposed/intake-heuristic.md). Paste the "Drop-in fragment" verbatim.

**Where it lands:** The top-level system prompt in the live Hermes runtime. Two encoding options:
1. **Recommended:** append to the top-level system prompt (always present, no skill-loading cost).
2. **Alternative:** create a high-priority always-loaded skill `intake-protocol`.

**Risk:** 🟡 over-delegation is the failure mode — agent delegates serial tasks because it misreads the gates. Watch for: subagents spawned for trivially-single-file tasks, subagents that immediately return "task too small to delegate."

**Verification:**
- **Immediate (manual):** next multi-repo task should open with a `delegate_task` fan-out, not a single `terminal`/`read_file` call.
- **Within 1 week (telemetry):** `delegate_task_count` per multi-repo session ≥ 1 in ≥70% of cases (H2 KPI target).
- **Within 1 week (telemetry):** `session_search_count` ≥ 1 in ≥80% of project-named sessions (H4 KPI target).

**Rollback:** Remove the drop-in fragment from the system prompt. Single revert.

**Tuning:** If over-delegation appears, tighten Gate 2 question 1 to require **3+ repos** instead of 2+. Telemetry will surface the call.

---

## Phase 4 — H1 memory prune (🟡 hot-path; reversible by reload)

**What:** execute the concrete prune plan in [orchestration/memory.md §"Concrete prune plan"](../orchestration/memory.md#concrete-prune-plan-apply-during-h1-rollout). Move procedural content to skills (build-pipeline, hermes-agent, systematic-debugging). Consolidate. Delete stale. Then add the two new declarative defaults.

**Order matters:**
1. Patch skills FIRST (so the procedural content isn't lost when memory is pruned).
2. Then memory.delete on the obsolete entries.
3. Then memory.save the two new defaults.

**Where it lands:**
- Live memory store (deletes and adds via `memory` tool action)
- 3 skills get `skill_manage(action='patch')` to absorb the moved content

**Risk:** 🟡 if a memory entry was actually load-bearing for the agent's behavior, removing it may surface as confusion in the next 1–2 sessions. The skills should compensate; verify.

**Verification:**
- Run `memory.get` after; confirm `memory_util_pct` is ≤ 50.
- Confirm the two new defaults are present: parallel-delegation, session-search.
- Run a build-pipeline session manually; confirm the agent finds the build-pipeline skill and proceeds normally (no "I don't know how to build this" failures).

**Rollback:** `memory.save` the deleted entries back. Memory is small; entries fit in a single doc to keep around for rollback. Save them aside before deleting:
```
memory.get('memory') > /opt/data/backup/memory.before-prune.txt
```

---

## Phase 5 — M2 skill tiering + M3 pitfalls (🟢 skill metadata + content; safe)

### 5A. M3 — patch pitfall blocks into 4 skills

**What:** edit (`skill_manage(action='patch')`) these skills, adding the M3 pitfall block from [workflows/deployment.md#recurring-environment-pitfalls](../workflows/deployment.md#recurring-environment-pitfalls-m3--applies-to-all-deployments):
- `build-pipeline`
- `nextjs-cloudflare-deployment`
- `project-deployment`
- `systematic-debugging` (its Common Failure Patterns table gains the same rows)

**Risk:** 🟢 additive content only.

**Verification:** `skill_view(name)` after; confirm pitfall section is present. Wait for next cron build; npm install / wrangler should succeed first-attempt instead of after a learn-and-retry cycle.

**Rollback:** Revert each `skill_manage` patch.

### 5B. M2 — encode skill tier in frontmatter

**What:** for each of the 74 skills, add `tier: active|insurance|archive` to the YAML frontmatter per the assignments in [capabilities/skills-index.md §"Skill Catalog Tiering"](../capabilities/skills-index.md#skill-catalog-tiering-m2-policy). Update the session-start scan to filter by tier.

**Risk:** 🟡 if the scan-filter code change is buggy, the agent may stop loading needed skills. Roll out in two sub-phases:
- **5B-a:** add `tier:` to all skill frontmatter (data-only change, no behavior change).
- **5B-b:** flip the scan filter to honor tier. Watch the next 10 sessions for missing skills; if anything misses, demote the filter from "Active-only + Insurance-by-keyword" to "Active + all Insurance" until trigger keywords are tuned.

**Verification:** H5 telemetry `skills_loaded` field should drop from ~74 candidates to ~33–50 (Active + triggered Insurance) per session. Latency on session start should decrease modestly.

**Rollback:** Revert the scan filter to "load everything"; the `tier:` frontmatter values become metadata-only with no behavior effect.

---

## Phase 6 — H5 telemetry layer (🟢 observational; cannot break production)

### 6A. Ship the writer helper

**What:** install `/opt/hermes/lib/telemetry.py` from [/assessment/proposed/telemetry-design.md §3](./proposed/telemetry-design.md#3-writer-helper-python-sketch). Wire `telemetry.append(...)` into the session-end hook and `telemetry.flush_partial(...)` into the gateway timeout warning + hard-stop handlers.

**Risk:** 🟢 telemetry is purely observational. Appending to a JSONL file can't break any production flow.

**Verification:** `tail -1 /opt/data/telemetry/sessions.jsonl` after the first new session; record should be well-formed JSON with all H1–H5 KPI fields populated.

**Rollback:** Comment out the `append()` call. JSONL stays on disk for later use.

### 🕐 Wait 7 days for data to accumulate.

### 6B. Ship the weekly rollup cron

**What:** create the `telemetry-rollup` cron job per [orchestration/scheduling.md M4](../orchestration/scheduling.md#proposed-cron-jobs-m4--specified-not-just-suggested) and [/assessment/proposed/telemetry-design.md §4](./proposed/telemetry-design.md#4-weekly-rollup-cron).

**Where it lands:** new cron job entry in Hermes scheduler. Script at `/opt/hermes/cron/telemetry_rollup.py`.

**Risk:** 🟢 watchdog mode (no LLM). If script fails, cron reports the error; no production impact.

**Verification:** Next Monday 09:00 UTC — Telegram should receive a markdown report. If the report shows "no telemetry yet", the writer (6A) didn't deploy correctly; debug.

**Rollback:** `cronjob(action='pause', name='telemetry-rollup')`.

### 6C. (Optional) Ship the `review-telemetry` skill

**What:** create the skill per [/assessment/proposed/telemetry-design.md §5](./proposed/telemetry-design.md#5-review-skill-review-telemetry). Not blocking; ship when the operator wants narrative quarterly analysis.

---

## Phase 7 — M4 new cron jobs (🟢 observational + one LLM-driven)

### 7A. `disk-memory-monitor` (every 30 min, watchdog)

Ship first — pure bash, zero LLM, immediate value.

**Verification:** First alert when disk or memory crosses 80% — confirms it works. If you don't trust it, run the script manually with thresholds tweaked low (e.g., 5%) to force an alert.

**Rollback:** `cronjob(action='pause', name='disk-memory-monitor')`.

### 7B. `linear-sprint-health` (daily 08:30 UTC, LLM-driven)

Ship second — needs `LINEAR_API_KEY` (already present in env per environment.md).

**Verification:** Tomorrow morning 08:30 — Telegram receives the report.

**Rollback:** `cronjob(action='pause', name='linear-sprint-health')`.

### 7C. `telemetry-rollup`

Already covered in Phase 6B.

---

## Phase 8 — M1 Claude Code disposition (operator decision)

The branch's annotation in `skills-index.md` and `deployment.md` is the **interim** state. The permanent disposition is operator's choice:

### Option A (recommended) — fix the auth
1. Set `ANTHROPIC_API_KEY` in `/opt/data/.env`.
2. Test: `claude -p "echo hello"` from a Hermes terminal session.
3. If it works: `skill_manage(action='patch')` to remove the `⚠️ BROKEN` banner from `skills-index.md`.
4. Optionally: add Anthropic as a second fallback in `config.yaml` (template in `configuration/providers.md`).

**Risk:** 🟢. **Verification:** print-mode call returns. **Rollback:** unset key.

### Option B — deprecate the path
1. Patch the `claude-code` skill with `STATUS: deprecated; route through delegate_task or codex`.
2. Update skills-index.md to remove from Active tier and move to Insurance or Archive.

**Risk:** 🟢. **Verification:** none needed. **Rollback:** restore skill.

---

## Phase summary table

| Phase | What | Risk | Reversibility | Depends on |
|---|---|---|---|---|
| 1 | Docs merge | 🟢 | trivial | — |
| 2 | H3 config (3 one-liners) | 🟡 | revert config | live config schema understood |
| 3 | H2+H4 intake protocol | 🟡 | revert prompt | Phase 2 stable |
| 4 | H1 memory prune | 🟡 | restore from backup | Phase 5A done (skills carry the load) |
| 5A | M3 pitfall patches | 🟢 | per-skill revert | — |
| 5B | M2 skill tiering | 🟡 | revert filter | optional after 5A |
| 6A | H5 telemetry writer | 🟢 | comment out call | — |
| 6B | H5 weekly rollup | 🟢 | pause cron | 6A + 7 days data |
| 7A | `disk-memory-monitor` | 🟢 | pause cron | — |
| 7B | `linear-sprint-health` | 🟢 | pause cron | LINEAR_API_KEY |
| 7C | `telemetry-rollup` | 🟢 | pause cron | 6A |
| 8 | M1 disposition | 🟢 | trivial | operator chooses A or B |

---

## What can run in parallel

- Phases 5A (M3 pitfall patches), 6A (telemetry writer), 7A (disk monitor), 8 (M1 disposition) — fully independent.
- Phases 2 and 3 should be sequential (config first, then prompt) to make any regressions easier to attribute.
- Phase 4 (memory prune) must be after 5A (skills patched) to avoid losing procedural knowledge in the window.

A realistic single-week schedule:

| Day | Phases |
|---|---|
| Mon | 1 (merge), 5A (M3 patches), 6A (telemetry writer), 8 (M1 disposition) |
| Tue | 2 (H3 config), 7A (disk monitor) |
| Wed | observe; check telemetry for boot/error issues |
| Thu | 3 (intake protocol) |
| Fri | observe; check next-day cron deliveries |
| Following Mon | 4 (memory prune), 7B (linear-sprint-health) |
| Mon +7 | 6B (telemetry rollup goes live), check first weekly report |
| Mon +14+ | 5B (skill tiering filter — only if 5B-a frontmatter is clean) |

---

## What to watch for after rollout

| Symptom | Likely cause | Action |
|---|---|---|
| Hermes won't boot after Phase 2 | Schema mismatch on `fallback_providers` or `stop_after` | Revert config; consult live provider/guardrail code; re-attempt with corrected keys |
| Agent over-delegates after Phase 3 | Gate 2 too permissive for this workload | Tighten Q1 (2+ repos → 3+ repos) |
| Agent confused after Phase 4 | Skill patch (5A) didn't carry the moved content | Restore memory from backup; re-do skill patches |
| Skills missing from session after 5B | Tier filter excluded a needed skill | Demote filter to "Active + all Insurance"; tune trigger keywords from telemetry |
| Telemetry rollup empty after 7 days | Writer hook not firing | Check session-end hook; verify `sessions.jsonl` is being written |
| `hard_stop_triggered` >5% in telemetry | Loop policy too tight, or genuine failure pattern | Investigate top error kinds first; loosen `stop_after` only if false-positive |

---

## Out-of-scope follow-ups (separate PRs later)

These were flagged in CLAUDE_REVIEW.md "What I deliberately did NOT propose" and remain for future work:

- **MCP server configuration** (Linear, Postgres, GitHub). Sizable project; needs credential gathering and toolset registration.
- **Increase `max_turns` past 90.** Decide from telemetry (`turn_count` distribution) rather than guessing.
- **Kanban orchestration mode.** Revisit only if telemetry shows current pipeline is the bottleneck.
- **Cross-session task resumption.** Needs a `/opt/data/tasks/` JSONL parallel to telemetry; defer until telemetry pattern is bedded in.
- **Spawn-depth=2 nested delegation.** Defer until parallel-decomposition heuristic (H2) shows depth=1 is the binding constraint.

---

*End of plan. The branch this came from is `claude-review`; the findings are in [CLAUDE_REVIEW.md](./CLAUDE_REVIEW.md); the drop-in artifacts are in [/assessment/proposed/](./proposed/).*
