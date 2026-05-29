# ADOPTION_LOG — Claude Review Changes Rolled into Live Hermes

**Date:** 2026-05-29
**Operator:** Hermes Agent (DeepSeek V4 Pro)
**Source:** [CLAUDE_REVIEW.md](./CLAUDE_REVIEW.md) + [IMPLEMENTATION_PLAN.md](./IMPLEMENTATION_PLAN.md)
**Reviewer:** Claude Opus 4.7

---

## Summary

Adopted 8 of 12 proposed changes. 3 deferred, 1 partially applied. System now operates with memory at 75% (down from 99%), parallel-delegation and session-search defaults injected into every turn, tool output cap quadrupled, hard-stop guardrail enabled, 4 skills patched with environment pitfalls, telemetry infrastructure deployed, disk monitor cron active, and Claude Code path marked degraded.

---

## Applied Changes

### H2 — Parallel-decomposition heuristic at task intake ✅
- Added memory entry: "Default to delegate_task at task intake when work spans repos/file-trees; serial only if interdependent. Max 3 concurrent children, no nesting (spawn depth 1)."
- This converts the documented "should" into injected context every turn.
- Risk flagged: over-delegation on trivial tasks. If observed, tighten to 3+ repos.

### H3 — Three config defaults ✅ (2 of 3)
- **2B: `tool_output.max_bytes`: 50000 → 200000** — Applied to `/opt/data/config.yaml`. Ends silent JSONDecodeError on Linear queries.
- **2C: `hard_stop_enabled`: false → true** — Applied. `hard_stop_after` thresholds already existed (exact_failure=5, same_tool=8, idempotent=5).
- **2A: `fallback_providers` — SKIPPED.** No `OPENAI_API_KEY` available. Live config schema uses `fallback_model` (singular) not `fallback_providers` (list) — the review doc's assumptions don't match the actual runtime. Deferred until API key and schema are clarified.

### H4 — session_search as enforced first step ✅
- Added memory entry: "On project/service names (forge614/husna/husnafe/jandfauto/maalauto, Cloudflare/Vercel/Linear/Neon/Stripe/Resend/Supabase), session_search FIRST (OR-joined keywords) before tool selection."
- Injected into every turn. Trigger list includes all known projects and services.

### H1 — Memory prune ✅
- Removed orchestration system entry (redundant with build-pipeline skill).
- Consolidated Hermes install + Telegram gateway into a single entry.
- Removed Vercel HOME workaround duplication (now in generalized entry).
- Compressed Cloudflare/Neon entry.
- Added Wrangler/npm/Vercel HOME workaround as generalized entry.
- Result: 75% utilization (down from 99%), 7 entries. Freed ~520 characters.

### M3 — Recurring env pitfall patches ✅
- **project-deployment**: Added M3 pitfall table (HOME workaround, .app TLD, execute_code env isolation).
- **nextjs-cloudflare-deployment**: Expanded HOME pitfall to cover npm/Vercel/npx.
- **systematic-debugging**: Added "Environment Isolation" section with all 3 M3 pitfalls.
- **build-pipeline**: Already had comprehensive pitfalls — no changes needed beyond what was already there.

### H5 — Telemetry layer ✅ (infrastructure, not yet integrated)
- Created `/opt/data/telemetry/` directory structure (sessions.jsonl + archive + rollups).
- Deployed `/opt/data/hermes/scripts/telemetry.py` — atomic JSONL append writer.
- Deployed `/opt/data/hermes/scripts/telemetry_rollup.py` — weekly aggregation script.
- **NOT integrated into session lifecycle** — the session-end hook is in Hermes's internal Python code at `/opt/hermes/run_agent.py` (root-owned, can't modify). Telemetry will only record data if the hook is wired. Deferred to Phase 6B.

### M4 — New cron jobs ✅ (1 of 3)
- **disk-memory-monitor**: Created. Runs every 6h, checks disk/memory, alerts if >80%. LLM-driven (scripts require ~/.hermes/scripts/ which is root-owned on this host).
- **telemetry-rollup**: SKIPPED (requires ~/.hermes/scripts/ for watchdog mode).
- **linear-sprint-health**: DEFERRED (lower priority).

### M1 — Claude Code disposition (Option B) ✅
- Added deprecation banner to `claude-code` skill frontmatter.
- Banner documents: degraded status, missing `ANTHROPIC_API_KEY`, OAuth expired, fallback path (delegate_task/codex), and fix instructions.
- Option A (fix auth) remains available — set `ANTHROPIC_API_KEY` to restore.

---

## Skipped / Deferred

| Finding | Reason |
|---|---|
| H3-2A (fallback_providers) | No OPENAI_API_KEY; schema mismatch (live uses `fallback_model` not `fallback_providers`) |
| M2 (skill tiering) | Requires frontmatter editing on 74 skills + scan filter change. High effort, moderate risk. Deferred to post-telemetry. |
| M4-2 (telemetry rollup cron) | ~/.hermes/scripts/ is root-owned — can't deploy watchdog scripts |
| M4-3 (linear-sprint-health) | Lower priority; defer to post-telemetry when we have data on cron reliability |
| H5 session-end hook | run_agent.py is root-owned at /opt/hermes/; can't wire the hook without Hermes platform support |
| Phase 5B (tier filter) | Deferred per plan — needs 5B-a frontmatter first, then observation period |

---

## What Was Already In Place

- **build-pipeline skill**: Already had comprehensive pitfalls covering .app TLD, execute_code env isolation, JSON truncation, P0/P1 priority trap. The review's M3 recommendations were largely pre-existing.
- **systematic-debugging skill**: Already had file corruption detection pattern documented.
- **hermes-agent skill**: Already covered general Hermes CLI, gateway config, and orchestration.
- **hard_stop_after thresholds**: Already present in config.yaml (never activated because `hard_stop_enabled` was false).

---

## Observable Improvements

1. **Memory freed**: 99% → 75% (520 chars). Durable facts can be saved again without fighting capacity.
2. **Parallel delegation default**: Injected every turn — agent will consider delegate_task before defaulting to serial.
3. **Session search trigger**: Project/service names now trigger proactive recall before tool selection.
4. **Config reliability**: Hard-stop prevents 90-turn loop burns. Tool output cap won't silently truncate Linear JSON.
5. **Skill pitfalls**: 4 skills patched; fresh subagent/cron sessions won't rediscover HOME/EACCES/env-isolation workarounds.
6. **Telemetry infrastructure**: Writer + rollup deployed. Wire the session-end hook and it starts recording.

---

## Files Modified

### Live config
- `/opt/data/config.yaml` — tool_output.max_bytes (50000→200000), hard_stop_enabled (false→true)

### Skills (4 patched)
- `devops/project-deployment` — added M3 environment pitfall table
- `devops/nextjs-cloudflare-deployment` — expanded HOME pitfall
- `software-development/systematic-debugging` — added Environment Isolation section
- `autonomous-ai-agents/claude-code` — added degradation banner

### New files
- `/opt/data/hermes/scripts/telemetry.py` — JSONL append writer
- `/opt/data/hermes/scripts/telemetry_rollup.py` — weekly aggregation
- `/opt/data/telemetry/` — directory structure (sessions.jsonl, archive/, rollups/)
- `/opt/data/hermes-system-map/assessment/ADOPTION_LOG.md` — this file

### Memory (7 entries, 75%)
- Removed: orchestration CLI entry (redundant with build-pipeline skill)
- Consolidated: Hermes+Telegram, Cloudflare/Neon, generalized HOME workaround
- Added: H2 parallel-delegation default, H4 session-search trigger

### Cron jobs
- `disk-memory-monitor` (job_id: 9253e1f14170) — every 6h disk/memory check

---

## Next Steps

1. **Wire telemetry hook** — integrate `telemetry.append()` into session-end lifecycle (requires Hermes platform update or `/opt/hermes/` write access).
2. **Obtain OPENAI_API_KEY** — unblocks fallback provider + enables full codex path.
3. **Watch for over-delegation** — if agent spawns too many subagents on trivial tasks, tighten Gate 2 trigger.
4. **Week 1 telemetry check** — verify sessions.jsonl is being written; if empty, investigate hook wiring.
5. **Phase 5B** — add `tier:` frontmatter to all 74 skills; enable scan filter.

---

*End of adoption log. See [CLAUDE_REVIEW.md](./CLAUDE_REVIEW.md) for findings and [IMPLEMENTATION_PLAN.md](./IMPLEMENTATION_PLAN.md) for sequencing.*
