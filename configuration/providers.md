# LLM Providers

This is a focused reference for the provider configuration. The authoritative source is [`config.yaml`](./config.yaml) (model + providers sections); this doc explains the **why** and the **decision points** the operator has when choosing fallbacks.

## Current state (after H3 rollout)

```yaml
model:
  default: deepseek-v4-flash
  provider: deepseek
  base_url: https://api.deepseek.com/v1

providers: {}                 # per-provider overrides (timeout, retry); empty by default

fallback_providers:           # H3: was [] — now configured
  - provider: openai
    model: gpt-4o-mini
    base_url: https://api.openai.com/v1
    api_key_env: OPENAI_API_KEY
```

## Primary: DeepSeek V4 Flash

| Property | Value |
|---|---|
| Provider | `deepseek` |
| Model | `deepseek-v4-flash` |
| Base URL | `https://api.deepseek.com/v1` |
| API key env | `DEEPSEEK_API_KEY` (in `/opt/data/.env`) |
| Vision | **No** — uses auxiliary model (extra hop, added latency) |
| Why this model | Fast, strong-coding, cheap per token, generous context |

## Fallback: OpenAI gpt-4o-mini

| Property | Value |
|---|---|
| Provider | `openai` |
| Model | `gpt-4o-mini` |
| Base URL | `https://api.openai.com/v1` |
| API key env | `OPENAI_API_KEY` |
| Why this model | Cheap, broadly available, good enough for most tool-use orchestration; trigger only when DeepSeek is unreachable or rate-limited |

### Why a fallback was added (H3)

Before H3, `fallback_providers: []` meant DeepSeek going down took Hermes fully offline. For a system whose user is on Telegram expecting responsiveness — and a build-pipeline cron that runs hourly — single-provider risk is asymmetric: low-probability event, high-impact outage. One fallback eliminates the failure mode at trivial cost (only paid when the fallback is invoked).

## Optional second fallback: Anthropic (when ANTHROPIC_API_KEY is available)

See [M1](../assessment/CLAUDE_REVIEW.md#m1--claude-code-path-is-broken-pick-a-route) for the Claude Code auth issue. If/when `ANTHROPIC_API_KEY` is set, add:

```yaml
  - provider: anthropic
    model: claude-haiku-4-5
    base_url: https://api.anthropic.com
    api_key_env: ANTHROPIC_API_KEY
```

This gives a three-deep provider chain (DeepSeek → OpenAI → Anthropic). Operationally three is the practical maximum; beyond that the agent spends more on retry orchestration than on the actual task.

## What `providers: {}` is for

The map (currently empty) is the place to override per-provider settings — different timeout for a slow provider, different retry count, custom headers. If you find DeepSeek and OpenAI need different `api_max_retries`, that override goes here:

```yaml
providers:
  deepseek:
    api_max_retries: 3
  openai:
    api_max_retries: 1        # we don't want long retries on a fallback
```

## Auxiliary models (separate from primary/fallback)

All auxiliary models (vision, web extract, compression, session search, etc.) use `provider: auto`, meaning Hermes picks the best available model from configured providers. See [`config.yaml`](./config.yaml) auxiliary section.

## Cost & rate-limit notes

- **DeepSeek**: cheapest per token in this configuration; primary for cost reasons.
- **OpenAI gpt-4o-mini**: ~5× the price of DeepSeek but still cheap; acceptable fallback cost.
- **Anthropic Claude Haiku**: cheap; useful as a third fallback or for specific tasks where Anthropic models excel (long-context reasoning, code review).

If telemetry (H5) shows fallback invocations > 5% of sessions, investigate **why** — probably a DeepSeek availability issue worth flagging to the provider, not a "switch primary" decision.
