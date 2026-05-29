# Configuration — Settings, Parameters, Constraints

## Model Configuration

```
model:
  default: deepseek-v4-flash
  provider: deepseek
  base_url: https://api.deepseek.com/v1
providers: {}

# H3 RECOMMENDATION: at least one fallback. Schema inferred —
# operator should confirm against live Hermes provider config.
fallback_providers:
  - provider: openai
    model: gpt-4o-mini
    base_url: https://api.openai.com/v1
    api_key_env: OPENAI_API_KEY
```

- **Primary provider**: DeepSeek via api.deepseek.com
- **Fallback configured**: OpenAI `gpt-4o-mini` (was `[]` — see [CLAUDE_REVIEW.md H3](../assessment/CLAUDE_REVIEW.md#h3--three-config-defaults-are-causing-avoidable-failures))
- **Multi-provider extensibility**: `providers` map still empty — add provider-specific overrides there if any fallback needs custom retry/timeout

## Agent Settings

```
agent:
  max_turns: 90              # Max tool calls per session
  gateway_timeout: 1800       # 30 min max session
  restart_drain_timeout: 180  # 3 min grace period on restart
  api_max_retries: 3          # API retry on failure
  tool_use_enforcement: auto  # Tool policy
  gateway_timeout_warning: 900  # Warning at 15 min
  clarify_timeout: 600        # 10 min for user to respond
  gateway_notify_interval: 180  # Status update every 3 min
  gateway_auto_continue_freshness: 3600  # 1 hr auto-continue
  image_input_mode: auto       # Image handling
  disabled_toolsets: []        # All toolsets enabled
```

**Key constraints:**
- **90 turn maximum** — hard stop after 90 tool calls
- **30 min session timeout** — session auto-ends after 30 min
- **3 API retries** — transient API failures are retried
- **No disabled toolsets** — all capabilities available

## Terminal Configuration

```
terminal:
  backend: local
  cwd: /opt/hermes
  timeout: 180               # 3 min default
  env_passthrough: []
  auto_source_bashrc: true   # Loads bash config
  persistent_shell: true     # Shell state persists between calls
```

**Key constraints:**
- **180s default timeout** — longer tasks need explicit timeout
- **600s foreground max** — absolute max for any foreground command
- **Environment isolation**: Only env vars in .env or explicitly set are available
- **No env passthrough**: Shell env vars from parent process don't flow through

## Container Settings

```
  docker_image: nikolaik/python-nodejs:python3.11-nodejs20
  container_cpu: 1
  container_memory: 5120      # 5GB RAM
  container_disk: 51200        # 50GB disk
  container_persistent: true   # State persists
```

**Key constraints:**
- **1 CPU core**: No parallel computation within a single task
- **5GB RAM**: Critical for OpenNext builds (needs ~3-4GB)
- **50GB disk**: Space for repos, builds, node_modules

## Output Limits

```
file_read_max_chars: 100000
tool_output:
  max_bytes: 200000          # H3: was 50000 — Linear JSON queries with
                              # descriptions were tripping the cap → silent
                              # JSONDecodeError. 4x headroom; 90-turn budget
                              # absorbs the marginal context cost.
  max_lines: 2000
  max_line_length: 2000
```

These are **hard limits**. Outputs above the cap are silently truncated. **Pagination is still preferred** when a single tool call regularly trips the cap — raising the cap further turns a missing-data bug into a context-bloat bug.

## Compression & Context Management

```
compression:
  enabled: true
  threshold: 0.5              # Compress when context is 50% full
  target_ratio: 0.2           # Compress to 20% of current
  protect_last_n: 20          # Keep recent 20 messages
  hygiene_hard_message_limit: 400  # Hard cap at 400 messages
  protect_first_n: 3          # Keep first 3 messages
```

Context compression kicks in automatically when the conversation reaches 50% of available context window. Recent 20 messages and first 3 are preserved.

## Tool Loop Guardrails

```
tool_loop_guardrails:
  warnings_enabled: true
  hard_stop_enabled: true      # H3: was false. Floor under "self-correct."
  warn_after:
    exact_failure: 2          # Warn after 2 identical failures
    same_tool_failure: 3      # Warn after 3 failures with same tool
    idempotent_no_progress: 2 # Warn after 2 no-progress loops
  stop_after:                  # H3 NEW: required with hard_stop_enabled.
                                # Schema inferred — operator confirm against live.
    exact_failure: 5
    same_tool_failure: 6
    idempotent_no_progress: 5
```

The system watches for looping behavior. Warnings fire first; if the agent doesn't self-correct, **hard stop** triggers at `stop_after` thresholds and returns control to the caller rather than burning the session budget. The 2:5 ratio gives the agent three chances to recover before the floor catches.

## Auxiliary Models

All use `provider: auto` — Hermes selects the best available model:
- **Vision**: Auxiliary model (DeepSeek V4 Flash is not natively vision)
- **Session search**: max_concurrency 3
- **Curator**: 600s timeout for skill management
- **Web extract**: 360s timeout for page extraction
- **Compression**: Context compression model

## Key Guardrails

| Constraint | Value | Impact |
|------------|-------|--------|
| Max tool turns | 90 | Hard stop after 90 calls |
| Session timeout | 30 min | Auto-ends long sessions |
| API retries | 3 | Transient failures retried |
| Stdout cap | 200KB (was 50KB — H3) | Outputs above cap silently truncated; paginate before raising further |
| File read cap | 100KB | Large files must be paginated |
| Memory cap | ~2.2KB | Tiny — fills fast, no auto-prune |
| Security scanner | .app TLD blocked | Must use Python urllib as workaround |
| Env inheritance | None in execute_code | Must use terminal() to get env vars |
| Concurrency | 3 subagents max | No further nesting |
