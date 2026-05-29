# Skills Index — 60+ Domain-Specific Capabilities

This Hermes instance ships with 60+ skills organized into 25 categories. Skills provide specialized knowledge — API endpoints, tool-specific commands, proven workflows, and pitfall documentation.

## Skill Loading Protocol

**Critical rule:** Before replying, scan available skills. If a skill matches or is even partially relevant, load it with `skill_view(name)` and follow its instructions. Err on the side of loading — it is better to have context you don't need than to miss critical steps.

Skills are loaded from two locations:
- **Built-in**: `/opt/data/skills/` (organized by category)
- **Custom**: `~/./skills/` (user-authored)

## Full Skill Catalog

### autonomous-ai-agents (Coding Delegation)
| Skill | Description | When Used |
|-------|-------------|-----------|
| `claude-code` | Delegate to Claude Code CLI for features, PRs, code review | **⚠️ BROKEN** — `ANTHROPIC_API_KEY` unset and OAuth expired (see [M1](../assessment/CLAUDE_REVIEW.md#m1--claude-code-path-is-broken-pick-a-route)). Until fixed: route coding work through `delegate_task` (Hermes-native) or `codex`. Skill should carry a `STATUS: broken` banner. |
| `codex` | Delegate to OpenAI Codex CLI | Occasional — alternative to Claude Code |
| `opencode` | Delegate to OpenCode CLI | Rare — PR review focus |
| `hermes-agent` | Configure, extend, or contribute to Hermes Agent itself | When user asks about Hermes config |
| `subagent-driven-development` | Execute plans via delegate_task subagents | Complex multi-repo features |

### creative (Design & Content)
| Skill | Description | Usage |
|-------|-------------|-------|
| `architecture-diagram` | Dark-themed SVG architecture/cloud/infra diagrams as HTML | Moderate — architecture docs |
| `ascii-art` | pyfiglet, cowsay, boxes, image-to-ascii | Rare — fun/novelty |
| `ascii-video` | Convert video/audio to colored ASCII MP4/GIF | Never used |
| `baoyu-comic` | Knowledge comics (educational, biography, tutorial) | Never used |
| `baoyu-infographic` | Infographics: 21 layouts × 21 styles | Never used |
| `claude-design` | Design one-off HTML artifacts (landing, deck, prototype) | Never used |
| `comfyui` | Generate images with ComfyUI | Never used |
| `design-md` | Author/validate Google's DESIGN.md token spec files | Never used |
| `excalidraw` | Hand-drawn Excalidraw JSON diagrams | Moderate — architecture diagrams |
| `humanizer` | Strip AI-isms, add real voice | Mild use — for blog posts |
| `ideation` | Generate project ideas via creative constraints | Never used |
| `manim-video` | Manim CE animations (3Blue1Brown style) | Never used |
| `p5js` | p5.js sketches: gen art, shaders, interactive, 3D | Never used |
| `pixel-art` | Pixel art with era palettes | Never used |
| `popular-web-designs` | 54 real design systems (Stripe, Linear, Vercel) as HTML/CSS | Never used |
| `pretext` | Build creative browser demos with @chenglou/p... | Never used |
| `sketch` | Throwaway HTML mockups: 2-3 design variants | Never used |
| `songwriting-and-ai-music` | Songwriting craft and Suno AI music prompts | Never used |
| `touchdesigner-mcp` | Control TouchDesigner via MCP | Never used |

### data-science
| Skill | Description | Usage |
|-------|-------------|-------|
| `jupyter-live-kernel` | Iterative Python via live Jupyter kernel | Rare — heavy data work |

### devops
| Skill | Description | Usage |
|-------|-------------|-------|
| `build-pipeline` | Cron-driven build pipeline for Linear issues | **Heavy** — runs every hour via cron |
| `kanban-orchestrator` | Decomposition playbook for orchestrator routing work through Kanban | Occasional |
| `kanban-worker` | Pitfalls and examples for Kanban workers | Occasional |
| `nextjs-cloudflare-deployment` | Deploy Next.js to Cloudflare Workers via OpenNext | Moderate — forge614 deploy |
| `project-deployment` | Collect, validate, wire up deployment credentials | Moderate |
| `webhook-subscriptions` | Webhook subscriptions for event-driven agent runs | Never used |

### dogfood
| Skill | Description | Usage |
|-------|-------------|-------|
| `dogfood` | Exploratory QA of web apps | Never used |

### email
| Skill | Description | Usage |
|-------|-------------|-------|
| `himalaya` | IMAP/SMTP email from terminal | Never used |

### gaming
| Skill | Description | Usage |
|-------|-------------|-------|
| `minecraft-modpack-server` | Host modded Minecraft servers | Never used |
| `pokemon-player` | Play Pokemon via headless emulator | Never used |

### github
| Skill | Description | Usage |
|-------|-------------|-------|
| `codebase-inspection` | Inspect codebases with pygount | Rare |
| `github-auth` | GitHub auth setup | Rare — one-time setup |
| `github-code-review` | Review PRs: diffs, inline comments | Moderate |
| `github-issues` | Create, triage, label, assign issues | Occasional |
| `github-pr-workflow` | PR lifecycle: branch, commit, open, CI, merge | **Heavy** — pipeline uses this |
| `github-repo-management` | Clone/create/fork repos, manage remotes | Occasional |

### mcp
| Skill | Description | Usage |
|-------|-------------|-------|
| `native-mcp` | MCP client: connect servers, register tools | Light — configured but not actively used |

### media
| Skill | Description | Usage |
|-------|-------------|-------|
| `gif-search` | Search/download GIFs from Tenor | Never used |
| `heartmula` | Suno-like song generation from lyrics + tags | Never used |
| `songsee` | Audio spectrograms/features via CLI | Never used |
| `spotify` | Play, search, queue, manage playlists | Never used |
| `youtube-content` | YouTube transcripts to summaries, threads, blogs | Rare |

### mlops
| Skill | Description | Usage |
|-------|-------------|-------|
| `huggingface-hub` | HuggingFace CLI: search/download/upload models, datasets | Never used |

### mlops/evaluation
| Skill | Description | Usage |
|-------|-------------|-------|
| `evaluating-llms-harness` | lm-eval-harness: benchmark LLMs | Never used |
| `weights-and-biases` | W&B: log ML experiments, sweeps | Never used |

### mlops/inference
| Skill | Description | Usage |
|-------|-------------|-------|
| `llama-cpp` | Local GGUF inference + HF Hub | Never used |
| `obliteratus` | Abliterate LLM refusals (diff-in-means) | Never used |
| `serving-llms-vllm` | vLLM: high-throughput LLM serving | Never used |

### mlops/models
| Skill | Description | Usage |
|-------|-------------|-------|
| `audiocraft-audio-generation` | MusicGen text-to-music, AudioGen text-to-sound | Never used |
| `segment-anything-model` | SAM: zero-shot image segmentation | Never used |

### mlops/research
| Skill | Description | Usage |
|-------|-------------|-------|
| `dspy` | DSPy: declarative LM programs, auto-optimize prompts, RAG | Never used |

### note-taking
| Skill | Description | Usage |
|-------|-------------|-------|
| `obsidian` | Read, search, create, edit notes in Obsidian vault | Never used |

### productivity
| Skill | Description | Usage |
|-------|-------------|-------|
| `airtable` | Airtable REST API via curl | Never used |
| `google-workspace` | Gmail, Calendar, Drive, Docs, Sheets | Never used |
| `linear` | Manage issues, projects, teams via GraphQL | **Heavy** — pipeline queries issues |
| `maps` | Geocode, POIs, routes via OpenStreetMap | Never used |
| `nano-pdf` | Edit PDF text/typos/titles via NL prompts | Never used |
| `notion` | Notion API: pages, databases, markdown | Never used |
| `ocr-and-documents` | Extract text from PDFs/scans | Never used |
| `powerpoint` | Create, read, edit .pptx decks | Never used |
| `teams-meeting-pipeline` | Operate Teams meeting summary pipeline | Never used |

### red-teaming
| Skill | Description | Usage |
|-------|-------------|-------|
| `godmode` | Jailbreak LLMs | Never used |

### research
| Skill | Description | Usage |
|-------|-------------|-------|
| `arxiv` | Search arXiv papers | Never used |
| `blogwatcher` | Monitor blogs and RSS feeds | Never used |
| `llm-wiki` | Karpathy's LLM Wiki: build/query interlinked markdown KB | Never used |
| `polymarket` | Query Polymarket: markets, prices, orderbooks | Never used |

### smart-home
| Skill | Description | Usage |
|-------|-------------|-------|
| `openhue` | Control Philips Hue lights, scenes, rooms | Never used |

### social-media
| Skill | Description | Usage |
|-------|-------------|-------|
| `xurl` | X/Twitter: post, search, DM, media, v2 API | Never used |

### software-development
| Skill | Description | Usage |
|-------|-------------|-------|
| `component-props-migration` | Migrate React component props with backward compat | Rare |
| `debugging-hermes-tui-commands` | Debug Hermes TUI slash commands | Rare |
| `hermes-agent-skill-authoring` | Author in-repo SKILL.md | Rare |
| `plan` | Plan mode: write markdown plan, no execution | Moderate — for complex features |
| `python-debugpy` | Debug Python via debugpy (DAP) | Never used |
| `requesting-code-review` | Pre-commit review: security scan, quality gates | Occasional |
| `spike` | Throwaway experiments to validate an idea | Rare |
| `systematic-debugging` | 4-phase root cause debugging | **Heavy** — debugging tasks |
| `test-driven-development` | TDD: RED-GREEN-REFACTOR | Occasional |
| `writing-plans` | Write implementation plans: bite-sized tasks | Moderate |

### yuanbao
| Skill | Description | Usage |
|-------|-------------|-------|
| `yuanbao` | Yuanbao groups: @mention users, query info | Never used |

## Usage Statistics

| Category | Total Skills | Never Used | Rarely Used | Occasionally | Moderate | Heavy |
|----------|-------------|------------|-------------|--------------|----------|-------|
| autonomous-ai-agents | 5 | 0 | 1 | 1 | 0 | 3 |
| creative | 19 | 15 | 3 | 1 | 0 | 0 |
| devops | 6 | 1 | 0 | 1 | 2 | 2 |
| github | 6 | 0 | 2 | 1 | 2 | 1 |
| software-development | 10 | 1 | 3 | 2 | 3 | 1 |
| All others | 28 | 25 | 2 | 1 | 0 | 0 |
| **Total** | **74** | **42** | **11** | **7** | **7** | **7** |

**56% of skills have never been used.** This represents massive untapped potential.

## Most Valuable Unused Skills

1. **`blogwatcher`** — RSS feed monitoring for competitive/market intelligence
2. **`webhook-subscriptions`** — Event-driven agent triggers (stripe, linear, github events)
3. **`google-workspace`** — Email, calendar, docs automation
4. **`spotify`** — Music control and playlist management
5. **`obsidian`** — Note-taking and knowledge management
6. **`notion`** — Database and page management
7. **`native-mcp`** — Custom MCP server integration
8. **`python-debugpy`** — Remote Python debugging via DAP

---

## Skill Catalog Tiering (M2 policy)

Three tiers govern which skills participate in the relevance scan at session start. **No skill is deleted**; tiering only changes scan cost and surfacing. The goal: keep the active scan focused on what this instance actually uses, without losing optionality on rare-but-valuable skills.

### Tier definitions

| Tier | What it means | Scan behavior |
|---|---|---|
| **Active** | Used in the last 30 days | Always scanned at session start; eligible for autoload |
| **Insurance** | Not used recently but domain-relevant for this instance (SaaS founder, multi-tenant auto-dealer) | Not scanned by default; loaded only when the user message contains a trigger keyword from the skill's frontmatter |
| **Archive** | Off-domain for this instance | Skipped entirely unless the user explicitly invokes by name |

### Movement rules (auto-tier; runs as part of M4's weekly telemetry rollup)

| From | To | Trigger |
|---|---|---|
| Active | Insurance | 60 days without being loaded |
| Insurance | Archive | 180 days without being loaded **AND** no triggering keyword seen |
| Archive | Insurance | Loaded once for any reason |
| Insurance | Active | Used (not just loaded) in any session |

The agent **never deletes** a skill. The operator can prune Archive tier manually, knowing that tier movement is reversible just by using a skill.

### Tier assignments for this instance (initial — operator adjusts as needed)

**Active (used moderately+ in the catalog usage stats):**
`build-pipeline`, `linear`, `github-pr-workflow`, `systematic-debugging`, `claude-code` (when fixed — see M1), `nextjs-cloudflare-deployment`, `project-deployment`, `excalidraw`, `architecture-diagram`, `writing-plans`, `plan`, `test-driven-development`, `requesting-code-review`, `subagent-driven-development`, `humanizer`, `github-code-review`, `github-issues`, `github-repo-management`, `codex`, `jupyter-live-kernel`, `kanban-orchestrator`, `kanban-worker`, `codebase-inspection`, `github-auth`, `component-props-migration`, `debugging-hermes-tui-commands`, `hermes-agent-skill-authoring`, `spike`, `hermes-agent`, `youtube-content`, `ascii-art`, `native-mcp`, `opencode`

**Insurance (domain-relevant for this instance, low-frequency):**
`webhook-subscriptions`, `google-workspace`, `notion`, `obsidian`, `blogwatcher`, `airtable`, `python-debugpy`, `ocr-and-documents`, `dogfood`, `nano-pdf`, `arxiv`, `xurl`, `huggingface-hub`, `llm-wiki`, `polymarket`, `himalaya`, `teams-meeting-pipeline`

**Archive (off-domain for a SaaS founder's instance):**
`minecraft-modpack-server`, `pokemon-player`, `comfyui`, `manim-video`, `p5js`, `pixel-art`, `baoyu-comic`, `baoyu-infographic`, `pretext`, `popular-web-designs`, `claude-design`, `design-md`, `sketch`, `ideation`, `ascii-video`, `songwriting-and-ai-music`, `heartmula`, `songsee`, `gif-search`, `spotify`, `touchdesigner-mcp`, `audiocraft-audio-generation`, `segment-anything-model`, `dspy`, `evaluating-llms-harness`, `weights-and-biases`, `llama-cpp`, `obliteratus`, `serving-llms-vllm`, `openhue`, `maps`, `powerpoint`, `godmode`, `yuanbao`

### Where to encode the tier

Two options for the operator:

1. **In skill frontmatter** (recommended): add `tier: active|insurance|archive` to each `SKILL.md`. Atomic, lives with the skill, easy to grep.
2. **Central manifest**: `/opt/data/skills/_tiers.yaml` with `{ active: [...], insurance: [...], archive: [...] }`. Faster to bulk-edit but creates a second source of truth.

The agent's session-start scan filters by tier:

```python
# pseudocode for the live system's skill-scanning code
def candidate_skills(user_message: str) -> list[str]:
    candidates = [s for s in all_skills() if s.tier == "active"]
    for s in all_skills():
        if s.tier == "insurance" and any(kw in user_message.lower() for kw in s.trigger_keywords):
            candidates.append(s)
        if s.tier == "archive" and s.name in user_message:  # explicit invocation only
            candidates.append(s)
    return candidates
```

### Expected impact (verify via H5 telemetry)

- Skill scan cost at session start: **-30 to -50%** (Active+triggered Insurance vs. all 74)
- Signal-to-noise in skill matching: improved (irrelevant skills not in the candidate pool)
- Reversibility: 100% — any use returns a skill to Active immediately
