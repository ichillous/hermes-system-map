# Guardrails — Hard Limits & Safety Constraints

Authoritative source: [`config.yaml`](./config.yaml). This doc explains each guardrail's **purpose** and the **decision criteria** for tuning it.

## Hard limits (cannot be exceeded mid-session)

| Guardrail | Value | Purpose | Tuning criteria |
|---|---|---|---|
| `agent.max_turns` | 90 | Hard stop after N tool calls | Raise only if telemetry (H5) shows ≥10% of sessions hitting the cap with `outcome: partial`. Don't guess; measure first. |
| `agent.gateway_timeout` | 1800s (30 min) | Auto-end long sessions | Unlikely to need change; complex tasks that exceed this should be cron-scheduled, not run interactively |
| `terminal.timeout` | 180s default, 600s foreground max | Per-command timeout | Per-call override via `timeout=` param is preferred over global change |
| `tool_output.max_bytes` | 200000 (H3: was 50000) | Stdout cap per tool call | Raise further only if pagination isn't viable for a specific high-value workflow; raising trades missing-data for context-bloat |
| `file_read_max_chars` | 100000 | `read_file` max | Use offset/limit for larger files; this cap is healthy |
| Memory cap | 2,200 chars (H1 target: ≤50% utilized) | Persistent KV store | Don't raise — the constraint forces good hygiene; instead enforce the Memory Write Decision Rule ([orchestration/memory.md](../orchestration/memory.md)) |
| Subagent concurrency | 3 (`delegate_task` max) | Parallel subagent ceiling | System-imposed; can't change here |
| Subagent spawn depth | 1 (no nested delegation) | Prevents coordination-collapse | System-imposed; restructure work at parent level instead |
| Docker container | 1 CPU, 5GB RAM, 50GB disk | Container resource cap | Monitor via M4 `disk-memory-monitor` cron; OpenNext builds use ~3-4 GB |

## Soft limits (warning → self-correct → hard stop)

After H3, the loop guardrail behaves as a **floor** rather than a warning-only system:

```yaml
tool_loop_guardrails:
  warnings_enabled: true
  hard_stop_enabled: true       # H3: was false
  warn_after:
    exact_failure: 2            # Warn at 2 identical failures
    same_tool_failure: 3
    idempotent_no_progress: 2
  stop_after:                    # H3 NEW
    exact_failure: 5            # Hard stop at 5 identical failures
    same_tool_failure: 6
    idempotent_no_progress: 5
```

The 2:5 ratio is deliberate: warning at 2 gives the agent three chances to self-correct before the floor catches at 5. Telemetry (H5 `hard_stop_triggered` KPI) should show <5% rate; if higher, investigate the failure patterns rather than relaxing the threshold.

## Security guardrails

### Lookalike-TLD scanner
- Blocks `.app` TLD domains from `terminal()` calls (security default; protects against typo-squatting).
- **Workaround for legitimate `.app` targets:** `execute_code()` + Python `urllib.request`. The scanner doesn't inspect Python execution.
- Documented as M3 pitfall in [workflows/deployment.md](../workflows/deployment.md#recurring-environment-pitfalls-m3--applies-to-all-deployments).

### Env passthrough
- `terminal.env_passthrough: []` — no shell env vars auto-inherit from the parent process.
- `execute_code()` inherits **nothing** — not even from `terminal`'s env.
- Only `/opt/data/.env` variables are loaded at startup.
- **Workaround:** `terminal('printenv VAR')` before `execute_code` block, pass the value through the prompt or write to a temp file. Also documented as M3 pitfall.

### Browser dialog policy
- `browser.dialog_policy: must_respond` — modal dialogs block all browser events until handled.
- Implication: avoid clicking buttons that trigger confirmation modals unless you have explicit dismissal logic ready.

## What's NOT guardrailed (deliberate)

- **No content filtering on tool inputs/outputs.** Hermes assumes the agent and the operator review what's happening.
- **No per-skill load limits.** Any skill can load; tiering (M2) governs which skills are *scanned*, not which can load on demand.
- **No rate-limiting on `delegate_task` over a session.** A single session can spawn many subagents (3 at a time × N waves). The intake heuristic (H2) is the policy that prevents over-delegation; no hard cap.
- **No cost ceiling per session.** Provider-side billing only. If you want a cost ceiling, the right place is the provider account, not Hermes.

## When to revisit these

- After H5 telemetry has 30 days of data: review `hard_stop_triggered` rate, `OUTPUT_TRUNCATED` error count, and turn-budget exhaustion rate. Tune `stop_after` and `max_turns` from evidence.
- After any incident: was the guardrail too tight, too loose, or absent? Add or adjust here.
- After memory hits 75% utilization again: revisit the H1 Memory Write Decision Rule, not the cap.
