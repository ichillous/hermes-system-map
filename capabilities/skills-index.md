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
