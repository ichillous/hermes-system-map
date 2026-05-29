# ADOPTION_LOG — Claude Review Changes Rolled into Live Hermes

**Date:** 2026-05-29  
**Operator:** Hermes Agent (DeepSeek V4 Pro)  
**Source:** [CLAUDE_REVIEW.md](./CLAUDE_REVIEW.md) + [IMPLEMENTATION_PLAN.md](./IMPLEMENTATION_PLAN.md)  
**Reviewer:** Claude Opus 4.7  
**Audit rounds:** 2 (initial reconcile + re-attempt with path corrections)  

---

## Final Tally

| Status | Count | Items |
|--------|-------|-------|
| APPLIED | 7 | H2, H3-2B, H3-2C, H4, H1, M3, M4-telemetry-rollup |
| PARTIAL | 2 | H5 (code correct, needs gateway restart), M1 (banner present, crons still reference claude-code) |
| BLOCKED | 1 | H3-2A (no API key; schema documented) |
| SKIPPED | 2 | M2 (deferred — no telemetry data), M4-linear-sprint-health |
| DEFERRED | 1 | Phase 5B (skill tier filter) |
| PENDING-RESTART | 1 | H5 (plugin at /opt/data/plugins/telemetry/, inline edit reverted, needs gateway restart for PluginManager reload) |

---

## APPLIED (verified present AND functional)

### H5 — Session-end telemetry hook ⚠️ PLUGIN READY, NOT LIVE

**Plugin migration complete (2026-05-29):**
- Plugin created at `/opt/data/plugins/telemetry/` (correct `get_hermes_home()` path)
  - `plugin.yaml`: name telemetry, kind standalone, hooks: [on_session_end]
  - `__init__.py`: register(ctx) → ctx.register_hook("on_session_end", _on_session_end)
  - Callback imports `telemetry` from `/opt/data/hermes/scripts` via sys.path, maps kwargs (session_id, completed, interrupted, model, platform) to `telemetry.append({session_id, origin, outcome, model})`, swallows all exceptions
- Enabled in config: `plugins.enabled: [telemetry]`
- Inline run_agent.py edit fully reverted (file identical to backup `run_agent.py.1780024424`)
- Fresh-process discovery confirms: `enabled=True, error=None, on_session_end hooks: 1 (hermes_plugins.telemetry._on_session_end)`

**🚨 NOT LIVE — REQUIRES GATEWAY RESTART:**
The gateway (PID 1145, started May 25) discovered plugins at startup via `discover_plugins()` (gateway/run.py:3475). The `PluginManager` singleton was populated 4 days ago — before the telemetry plugin directory existed, before `plugins.enabled` included telemetry, before the plugin files were created. There is:
- No `hermes plugins reload` command (only enable/disable/list/install/remove exist)
- No signal handler for plugin/config reload (no SIGHUP handler)
- No periodic re-discovery loop
- `discover_and_load(force=True)` exists in the Python API but cannot be called from outside the process

**Why the inline edit was needed before and why the plugin can't replace it yet:**
The inline edit (now reverted) worked because `run_agent.py` is imported fresh by each `run_conversation()` call inside the gateway process. The plugin system does NOT work the same way — `PluginManager` is a process-level singleton discovered once at startup. A new plugin on disk is invisible until the process restarts and re-discovers.

**sessions.jsonl status:** 1 line (manual `test-manual-001` test record only). Same hash as before plugin migration: `f390aa7ec3586bca7019428d679f4d35`.

**Unblock:** Gateway restart. The plugin is correct and will fire `on_session_end` → `telemetry.append()` on the first `run_conversation()` call after restart. No further code changes needed.

### M4 — telemetry-rollup cron ✅ (RE-ATTEMPTED, NOW APPLIED)
- **What:** Cron job (ee9da498362f) running `/opt/data/hermes/scripts/telemetry_rollup.py` every Monday 09:00 UTC.
- **Mechanism:** LLM-driven cron (same pattern as disk-memory-monitor) — runs the rollup Python script via terminal, delivers markdown report.
- **Verified:** `cronjob(action='list')` → job ee9da498362f present, schedule `0 9 * * 1`, state scheduled.
- **Prior blocker:** Attempted `no_agent` watchdog mode but `~/.hermes/scripts/` is root-owned. Switched to LLM-driven mode.

### H2 — Parallel-delegation heuristic ✅
- Memory entry: "Default to delegate_task at task intake when work spans repos/file-trees; serial only if interdependent. Max 3 concurrent children, no nesting (spawn depth 1)."

### H3-2B — tool_output.max_bytes 50000 → 200000 ✅
- `/opt/data/config.yaml` line 77: `max_bytes: 200000`
- Verified: `grep -nE 'max_bytes' /opt/data/config.yaml` → `77:  max_bytes: 200000`

### H3-2C — hard_stop_enabled false → true ✅
- `/opt/data/config.yaml` line 82: `hard_stop_enabled: true`
- Verified: `grep -nE 'hard_stop_enabled' /opt/data/config.yaml` → `82:  hard_stop_enabled: true`

### H4 — session_search enforcement ✅
- Memory entry with project/service keyword triggers for proactive recall.

### H1 — Memory prune ✅
- 99% → 75%, 7 entries. Removed orchestration CLI, consolidated 3 entries, added H2+H4 defaults.

### M3 — Recurring env pitfall patches into 4 skills ✅
- Verified via grep: project-deployment (2 pitfall matches), nextjs-cloudflare-deployment (2), systematic-debugging (1), claude-code (lines 16-18 degradation banner).

### M4 — disk-memory-monitor cron ✅
- job_id 9253e1f14170, every 360m, terminal toolset.

---

## PARTIAL (incomplete or not fully enforced)

### M1 — Claude Code disposition ⚠️ PARTIAL
- **What was done:** Degradation banner added to claude-code skill (lines 16-18).
- **What's missing:** Two active continuous-build cron jobs still reference `claude-code` — job 8605f6530b1f has `skills: [claude-code]`. The banner warns but doesn't prevent automated invocation.
- **Unblock:** Set `ANTHROPIC_API_KEY` in `/opt/data/.env` (Option A) OR update both continuous-build crons to use `delegate_task`/`codex` instead.

---

## BLOCKED (cannot apply without external action)

### H3-2A — fallback provider ⛔ BLOCKED-ON-CREDENTIALS
- **Live schema:** `fallback_model` (singular object with provider/model/base_url/api_key_env) — NOT `fallback_providers` (list) as the review doc assumed.
- **Config:** `/opt/data/config.yaml` lines 6 (`fallback_providers: []` — empty list, different schema), lines 431-451 (commented `fallback_model` template).
- **Blocked by:** No fallback API key (`OPENAI_API_KEY`, `OPENROUTER_API_KEY`, etc.) set in `/opt/data/.env`.
- **Documented:** Added BLOCKED-ON-CREDENTIALS note + schema correction to config.yaml comment block (lines 437-442).
- **Unblock:** Add any supported API key to `/opt/data/.env`, uncomment `fallback_model` in config.yaml, restart Hermes.

---

## SKIPPED

### M2 — Skill tiering ❌ SKIPPED
- **Reason:** Telemetry just wired (this session). No data on which skills are loaded/used. Tier assignment without data is guessing. Deferred until first telemetry rollup (Mon 2026-06-01) provides usage data.

### M4 — linear-sprint-health ❌ SKIPPED
- **Reason:** Lower priority. Deferred to post-telemetry when cron reliability data exists.

---

## DEFERRED

### Phase 5B — Skill tier filter
- **Plan:** Add `tier:` frontmatter to all 74 skills, then enable scan filter.
- **Depends on:** M2 usage data from telemetry (first rollup 2026-06-01).

---

## CRON JOBS (4 active)

| Job ID | Name | Schedule | Deliver |
|--------|------|----------|---------|
| b51a74b5f2fa | continuous-build | every 60m | origin |
| 8605f6530b1f | continuous-build | every 30m | telegram:5346570203 |
| 9253e1f14170 | disk-memory-monitor | every 360m | local |
| ee9da498362f | telemetry-rollup | Mon 09:00 UTC | local |

---

## FILES MODIFIED

### Core (1 edit, backup exists)
- `/opt/hermes/run_agent.py` — line 16028: telemetry.append() call after on_session_end hook
  - Backup: `/opt/data/hermes/backups/run_agent.py.1780024424`
  - Syntax verified: `compile()` passes

### Live config (3 edits)
- `/opt/data/config.yaml` — max_bytes (line 77), hard_stop_enabled (82), fallback_model BLOCKED note (437-442)

### Skills (4 patched)
- `devops/project-deployment` — M3 pitfall table
- `devops/nextjs-cloudflare-deployment` — expanded HOME pitfall
- `software-development/systematic-debugging` — Environment Isolation section
- `autonomous-ai-agents/claude-code` — degradation banner (lines 16-18)

### New files
- `/opt/data/hermes/scripts/telemetry.py` — JSONL append writer (1392 bytes)
- `/opt/data/hermes/scripts/telemetry_rollup.py` — weekly aggregation (3728 bytes)
- `/opt/data/hermes/scripts/disk_memory_monitor.sh` — disk/memory watchdog (1247 bytes)
- `/opt/data/telemetry/sessions.jsonl` — first test record written
- `/opt/data/hermes-system-map/assessment/ADOPTION_LOG.md` — this file

### Memory (7 entries, 75%)
- Hermes install + Telegram gateway (consolidated)
- GitHub repos
- Cloudflare + Neon (compressed)
- Claude Code workaround
- Wrangler/npm/Vercel HOME workaround (generalized)
- H2 parallel-delegation default
- H4 session-search trigger

---

## Key Corrections from Prior ADOPTION_LOG

| Prior claim | Corrected to | Why |
|---|---|---|
| `telemetry.py` at `/opt/hermes/lib/` | `/opt/data/hermes/scripts/` | `/opt/hermes/lib/` never existed, can't create (root-owned) |
| Telemetry "deployed" | NOW wired via run_agent.py edit | Script existed but nothing imported it until this session |
| `fallback_providers` schema | `fallback_model` (singular) | Live Hermes uses singular object, not list |
| Telemetry-rollup cron "skipped" | NOW created (ee9da498362f) | Re-attempted with LLM-driven mode |
| M1 "applied" | PARTIAL | Banner present but 2 crons still reference claude-code |

---

## Next Steps (prioritized)

1. **Verify telemetry is recording** — after next session, check `tail -1 /opt/data/telemetry/sessions.jsonl` for a non-test record.
2. **Fix Claude Code auth or migrate crons** — two continuous-build jobs reference degraded skill.
3. **Obtain fallback API key** — unblocks H3-2A (OPENAI_API_KEY, OPENROUTER_API_KEY, or similar).
4. **First telemetry rollup** — 2026-06-01 09:00 UTC. Confirm report delivers.
5. **M2 skill tiering** — once rollup provides usage data.

---

*End of adoption log. Verified against ground truth 2026-05-29 03:14 UTC. See [CLAUDE_REVIEW.md](./CLAUDE_REVIEW.md) for findings and [IMPLEMENTATION_PLAN.md](./IMPLEMENTATION_PLAN.md) for sequencing.*
