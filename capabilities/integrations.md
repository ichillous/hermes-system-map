# Integrations — External APIs & Services

## Currently Wired

| Service | Auth Method | Usage Level | Notes |
|---------|------------|-------------|-------|
| **GitHub** | PAT (ghp_*) in remote URLs | Heavy | 3 repos: forge614-next (public), husna (private), husnafe (private) |
| **Linear** | Personal API key (lin_api_*) in env | Heavy | FORG (Forge614) and HUS (Husna) teams |
| **Telegram** | Bot token in config + .env | Heavy | Primary communication gateway |
| **DeepSeek** | API key in .env | Heavy | Primary LLM provider |
| **Cloudflare** | API token (cfut_*) | Moderate | forge614-next deployment, zone management |
| **Neon** | API key | Moderate | PostgreSQL database for forge614 |
| **Stripe** | Secret key (sk_live_/sk_test_) | Moderate | Payment processing |
| **Resend** | API key (re_*) | Light | Email delivery |
| **Supabase** | Anon key + service role JWT | Light | Database/Auth for jandfauto, maalauto |
| **Google OAuth** | Client ID + secret | Light | Authentication |

## Not Yet Wired (Available)

| Service | Skill/Integration | What It Would Enable |
|---------|------------------|---------------------|
| **Vercel** | project-deployment | husnafe frontend deployment |
| **Airtable** | airtable | Database/CRM operations |
| **Google Workspace** | google-workspace | Email, calendar, docs automation |
| **Notion** | notion | Project management, documentation |
| **Spotify** | spotify | Music playback control |
| **OpenAI** | Codex, vision | Alternative coding agent, vision |
| **Anthropic** | Claude Code | Coding subagent delegation |
| **Twitter/X** | xurl | Social media posting, search |
| **HuggingFace** | huggingface-hub | Model discovery, dataset management |
| **YouTube** | youtube-content | Transcripts, summaries, content |
| **Polymarket** | polymarket | Prediction market data |
| **arxiv** | arxiv | Academic paper search |
| **Webhooks (any)** | webhook-subscriptions | Event-driven agent triggers |

## MCP Server Configuration

MCP (Model Context Protocol) is available via `native-mcp` skill but **not currently configured**. This means no external tool servers are connected, representing a significant untapped capability for database queries, API integrations, and service automation.
