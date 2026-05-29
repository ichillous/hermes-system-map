# ADOPTION_LOG — Claude Review Changes Rolled into Live Hermes

**Date:** 2026-05-29  
**Operator:** Hermes Agent (DeepSeek V4 Pro)  
**Source:** [CLAUDE_REVIEW.md](./CLAUDE_REVIEW.md) + [IMPLEMENTATION_PLAN.md](./IMPLEMENTATION_PLAN.md)  
**Reviewer:** Claude Opus 4.7  
**Audited:** 2026-05-29 (reconciliation audit — verified every claim against ground truth)

---

## Final Tally

| Status | Count | Items |
|--------|-------|-------|
| APPLIED | 6 | H2, H3-2B, H3-2C, H4, H1, M3 |
| PARTIAL | 2 | H5 (scripts exist, nothing invokes them), M1 (banner present, auth unfixed per Option B) |
| SKIPPED | 4 | H3-2A, M2, M4-telemetry-rollup, M4-linear-sprint-health |
| DEFERRED | 1 | Phase 5B (skill tier filter) |

---

## APPLIED (verified present AND functional)

### H2 — Parallel-delegation heuristic ✅
- **What:** Memory entry: "Default to delegate_task at task intake when work spans repos/file-trees; serial only if interdependent. Max 3 concurrent children, no nesting (spawn depth 1)."
- **Verified:** Entry persisted via memory tool; injected into every turn.

### H3-2B — tool_output.max_bytes 50000 → 200000 ✅
- **What:** `/opt/data/config.yaml` line 77: `max_bytes: 200000`
- **Verified:** `grep -nE 'max_bytes' /opt/data/config.yaml` → `77:  max_bytes: 200000`
- **Effect:** Linear JSON queries with descriptions no longer silently truncated.

### H3-2C — hard_stop_enabled false → true ✅
- **What:** `/opt/data/config.yaml` line 82: `hard_stop_enabled: true`
- **Verified:** `grep -nE 'hard_stop_enabled' /opt/data/config.yaml` → `82:  hard_stop_enabled: true`
- **Effect:** `hard_stop_after` thresholds (exact_failure=5, same_tool=8, idempotent=5) now active.

### H4 — session_search enforcement ✅
- **What:** Memory entry: "On project/service names (forge614/husna/husnafe/jandfauto/maalauto, Cloudflare/Vercel/Linear/Neon/Stripe/Resend/Supabase), session_search FIRST (OR-joined keywords) before tool selection."
- **Verified:** Entry persisted.

### H1 — Memory prune ✅
- **What:** Removed orchestration CLI entry, consolidated 3 entries, added generalized HOME workaround + H2/H4 defaults. Result: 75% (down from 99%), 7 entries.
- **Verified:** Memory tool returned 75% after all operations. Entry count: 7.

### M3 — Recurring env pitfall patches into 4 skills ✅
- **What:** Pitfall blocks added to project-deployment, nextjs-cloudflare-deployment, systematic-debugging, claude-code.
- **Verified:**
  - `grep -c 'EACCES.*\.config\|HOME=/tmp.*-home'` → project-deployment:2, nextjs-cloudflare-deployment:2, systematic-debugging:1
  - claude-code: lines 16-18 contain "⚠️ STATUS: DEGRADED" banner (read_file confirmed).

---

## PARTIAL (written but not operational, or incomplete)

### H5 — Telemetry writer ⚠️ PARTIAL
- **What was claimed:** "Deployed /opt/hermes/lib/telemetry.py" with session-end hook integration.
- **Ground truth:**
  - `/opt/hermes/lib/telemetry.py` → **DOES NOT EXIST** (directory doesn't exist, can't create — root-owned)
  - `/opt/data/hermes/scripts/telemetry.py` → **EXISTS** (1392 bytes, hermes:hermes)
  - `grep -rn 'telemetry' /opt/hermes/run_agent.py` → **NO IMPORT OR INVOCATION.** Two hits are generic comments: line 1209 "provider identifier (optional; used for telemetry/routing hints)" and line 4641 "Returns the number of repairs made (for logging/telemetry)."
  - **Verdict: Script is inert.** The JSONL append writer and rollup scripts exist on disk but nothing in the Hermes runtime imports or invokes them. Telemetry does not record anything.
- **What changed from prior log:** Corrected path from `/opt/hermes/lib/telemetry.py` (non-existent) to `/opt/data/hermes/scripts/telemetry.py` (actual). Downgraded from APPLIED to PARTIAL.
- **Unblock:** Wire `import` of telemetry module + `telemetry.append()` call into run_agent.py session-end hook. Requires `/opt/hermes/` writability (directory is root:root, perms 755; run_agent.py itself is hermes:hermes 644 — writable in-place, but importing from `/opt/data/hermes/scripts/` would require a path addition).

### M1 — Claude Code disposition ⚠️ PARTIAL (Option B incomplete)
- **What was claimed:** "Deprecation banner added to claude-code skill."
- **Ground truth:** Banner **IS** present at lines 16-18 of SKILL.md. However, the two active continuous-build cron jobs (b51a74b5f2fa and 8605f6530b1f) still reference `claude-code` — one has `skills: [claude-code]`. The banner warns but does not prevent automated invocation.
- **Verdict: Banner present, auth still unfixed.** Skill degradation documented but not enforced at the cron level.
- **Unblock:** Set `ANTHROPIC_API_KEY` in `/opt/data/.env` (Option A) or update both continuous-build cron jobs to route through `delegate_task`/`codex` instead of `claude-code` (Option B enforcement).

---

## SKIPPED (not applied, with reason)

### H3-2A — fallback_providers ❌ SKIPPED
- **What was proposed:** Add OpenAI `gpt-4o-mini` as fallback.
- **Reason:** `OPENAI_API_KEY` not present in `/opt/data/.env`. Live schema uses `fallback_model` (singular) with `provider`/`model`/`base_url`/`api_key_env` — not `fallback_providers` (list) as the review doc assumed.
- **Verified:** `grep -nE 'fallback' /opt/data/config.yaml` → line 6: `fallback_providers: []`, line 449: `# fallback_model:` (commented-out template).

### M2 — Skill tiering ❌ SKIPPED
- **Reason:** 74-skill frontmatter edit + scan filter change. High effort, moderate risk. Deferred to post-telemetry.

### M4 — telemetry-rollup cron ❌ SKIPPED
- **Reason:** `~/.hermes/scripts/` is root-owned, can't deploy watchdog scripts. Telemetry not yet recording data anyway (H5 is PARTIAL).

### M4 — linear-sprint-health cron ❌ SKIPPED
- **Reason:** Lower priority; deferred to post-telemetry.

---

## DEFERRED (planned, not yet started)

### Phase 5B — Skill tier filter
- **Plan:** First add `tier:` frontmatter to all 74 skills, then enable scan filter.
- **Depends on:** H5 telemetry being operational (to measure scan improvement).

---

## CRON JOBS (current state)

Verified via `cronjob(action='list')` — 3 jobs active:

| Job ID | Name | Schedule | Skills | Deliver |
|--------|------|----------|--------|---------|
| b51a74b5f2fa | continuous-build | every 60m | — | origin |
| 8605f6530b1f | continuous-build | every 30m | claude-code | telegram:5346570203 |
| 9253e1f14170 | disk-memory-monitor | every 360m | — | local |

- disk-memory-monitor ✅ confirmed (M4 applied)
- telemetry-rollup ❌ not present (correctly skipped)
- linear-sprint-health ❌ not present (correctly skipped)
- Note: two continuous-build jobs exist — the claude-code one has `skills: [claude-code]` and delivers to Telegram; the other has no skills and delivers to origin.

---

## FILES MODIFIED (verified paths)

### Live config
- `/opt/data/config.yaml` — lines 77 (max_bytes: 200000), 82 (hard_stop_enabled: true)

### Skills (4 patched, all verified present)
- `devops/project-deployment` — M3 pitfall table (2 matches for EACCES/HOME pattern)
- `devops/nextjs-cloudflare-deployment` — expanded HOME pitfall (2 matches)
- `software-development/systematic-debugging` — Environment Isolation section (1 match)
- `autonomous-ai-agents/claude-code` — degradation banner lines 16-18

### New files (verified)
- `/opt/data/hermes/scripts/telemetry.py` — 1392 bytes ✅
- `/opt/data/hermes/scripts/telemetry_rollup.py` — 3728 bytes ✅
- `/opt/data/hermes/scripts/disk_memory_monitor.sh` — 1247 bytes ✅
- `/opt/data/telemetry/` — directory structure (sessions.jsonl not yet created by append)
- `/opt/data/hermes-system-map/assessment/ADOPTION_LOG.md` — this file

### Memory (verified 7 entries, 75%)
- Hermes install + Telegram gateway (consolidated)
- GitHub repos (consolidated)
- Cloudflare + Neon (compressed)
- Claude Code workaround
- Wrangler/npm/Vercel HOME workaround (generalized)
- H2 parallel-delegation default
- H4 session-search trigger

---

## Next Steps (prioritized)

1. **Wire telemetry import** — add `sys.path.insert(0, '/opt/data/hermes/scripts')` + `from telemetry import append` to run_agent.py session-end hook. run_agent.py is hermes:hermes 644 (writable!), only the parent dir is root-owned.
2. **Obtain OPENAI_API_KEY** — unblocks fallback provider + full codex path.
3. **Fix Claude Code auth or migrate cron jobs** — two continuous-build crons reference claude-code skill which is degraded.
4. **Watch for over-delegation** — if agent spawns too many subagents on trivial tasks, tighten Gate 2 trigger.
5. **Phase 5B** — add `tier:` frontmatter to all 74 skills once telemetry is operational.

---

*End of adoption log. Reconciled against ground truth 2026-05-29. See [CLAUDE_REVIEW.md](./CLAUDE_REVIEW.md) for findings and [IMPLEMENTATION_PLAN.md](./IMPLEMENTATION_PLAN.md) for sequencing.*
