# Tools & Capabilities — Complete Inventory

Every tool available to this Hermes agent instance, categorized by function. For each tool: **what it does**, **when it's invoked**, **how often**, and **integration notes**.

---

## 1. Core Execution Tools (Heavy Use)

### `terminal`
- **What**: Execute shell commands on the Linux host. Supports foreground (return when done), background (for servers/watchers), PTY (for interactive CLIs).
- **When**: Every session — git operations, npm builds, API calls, file manipulation, process management.
- **Frequency**: 10-50+ calls per session (highest volume tool).
- **Limits**: 180s default timeout, 600s foreground max, 200KB stdout cap, `.app` TLD security scanner blocks certain domains.
- **Pro tips**: Use `workdir` for per-command cwd. Background + `notify_on_complete` for long builds. PTY for Claude Code/Codex.

### `execute_code`
- **What**: Run Python scripts with full `hermes_tools` import access (read_file, write_file, search_files, patch, terminal). Handles loops, filtering, conditional logic — anything that would require 3+ sequential tool calls.
- **When**: Any multi-step data processing, file transformation, batch API calls, or conditional logic.
- **Frequency**: 5-15 calls per session on complex tasks.
- **Limits**: 5-minute timeout, 200KB stdout, max 50 tool calls per script, NO env var inheritance.
- **Pro tips**: Use `from hermes_tools import terminal` to access shell env vars. Use `retry()` for transient failures.

### `patch`
- **What**: Fuzzy find-and-replace for file editing. 9 matching strategies — whitespace-tolerant. Returns unified diff. Auto-runs syntax checks.
- **When**: Targeted edits in code files (replacing function bodies, fixing typos, updating configs).
- **Frequency**: 5-30 per session during coding/debugging tasks.
- **Limits**: Requires unique match unless `replace_all=True`. Can mangle TSX with literal backslash sequences.
- **Pro tips**: For TSX/JSX with special characters, fall back to `execute_code()` + Python `str.replace()`.

### `write_file`
- **What**: Create or overwrite files. Auto-creates parent directories. Runs linter on .py/.json/.yaml/.toml.
- **When**: Creating new files, writing documentation, generating configs.
- **Frequency**: 3-15 per session.
- **Pro tips**: Use for bulk file creation. Linter catches only NEW errors, not pre-existing ones.

---

## 2. File System Tools (Heavy Use)

### `read_file`
- **What**: Read text files with line numbers, offset/limit pagination.
- **When**: Inspecting source code, configs, logs, error output.
- **Frequency**: 10-40 per session.
- **Limits**: 100KB character cap, ~2000 line cap. Cannot read binary files.
- **Pro tips**: Use with offset/limit for large files. Suggests similar filenames if path wrong.

### `search_files`
- **What**: Ripgrep-backed file search. Two modes: content (regex in files) and files (glob pattern matching).
- **When**: Finding references, locating imports, searching for patterns, listing files.
- **Frequency**: 5-20 per session.
- **Pro tips**: Use `file_glob` parameter to narrow by extension. `output_mode='count'` for quick stats. `files` target replaces `ls`.

---

## 3. Orchestration & Delegation Tools (Moderate Use)

### `delegate_task`
- **What**: Spawn 1-3 parallel subagents in isolated contexts. Each gets its own conversation, terminal, toolset. Returns summary only (intermediate results never enter parent context).
- **When**: Parallel coding tasks across repos, independent research, multi-repo fixes.
- **Frequency**: 0-5 per session. Underutilized — should be used more for any independent workstream.
- **Limits**: Max 3 concurrent children. Max spawn depth = 1 (no nested delegation). Subagents have NO parent memory. Cannot use clarify/memory/send_message.
- **⚠️ Underutilized**: This is the #1 untapped capability. Most tasks that could be parallelized still run sequentially.

### `cronjob`
- **What**: Schedule recurring tasks. Supports prompt-based agents, bare scripts, chained jobs (context_from), per-job model overrides, restricted toolsets, workdir.
- **When**: Continuous build pipelines, monitoring, recurring reports.
- **Frequency**: Currently 1 active pipeline (build). Could support 5-10+.
- **Limits**: Jobs run in fresh sessions with no chat history. Prompts must be self-contained.
- **Pro tips**: Use `enabled_toolsets` to cut token cost for restricted jobs. Chain with `context_from` for data pipeline.

### `session_search`
- **What**: Full-text search across all past conversations. FTS5-backed with LLM-generated summaries.
- **When**: Cross-session recall — "we did this before", "how did we fix X", "remember the deploy config".
- **Frequency**: 0-2 per session. Should be used more proactively.
- **Limits**: Max 5 sessions returned per query. Uses FTS5 with AND by default — use `OR` between keywords for recall.
- **⚠️ Underutilized**: Rarely used proactively. Should be first tool call when user references past work.

### `memory`
- **What**: Persistent key-value store (2,200 chars, ~2.2KB). Two targets: 'user' (profile/preferences) and 'memory' (environment facts).
- **When**: Saving user preferences, project conventions, environment quirks, corrections.
- **Frequency**: 0-3 per session.
- **Limits**: 2200 character cap. Injected into EVERY turn. Currently at 99% capacity (2187 chars). Critical — needs pruning.
- **⚠️ Critical**: Memory is nearly full. New facts will be rejected until space is freed. Prioritize what survives.

---

## 4. Communication Tools (Moderate Use)

### `send_message`
- **What**: Send message to connected platforms. Supports text, media attachments (MEDIA:/path), threading.
- **When**: Delivering results to alternate channels, scheduled reports via cron.
- **Frequency**: 1 per session (auto-delivery by default).
- **Limits**: Requires known target or list first. Platforms: Telegram, Discord, Slack, Signal, Matrix, Yuanbao.

### `clarify`
- **What**: Ask user for input. Supports multiple choice (up to 4) or open-ended.
- **When**: Ambiguous tasks, trade-off decisions, asking for credentials.
- **Frequency**: 0-2 per session.
- **Pro tips**: Prefer making a reasonable default over clarifying for low-stakes decisions.

### `text_to_speech`
- **What**: Convert text to audio. Returns MEDIA: path for audio delivery.
- **When**: Voice memos, spoken responses.
- **Frequency**: Rarely used.

---

## 5. Web & Browser Tools (Moderate Use)

### `browser_navigate` / `browser_snapshot` / `browser_click` / `browser_type` / `browser_scroll` / `browser_back` / `browser_press` / `browser_console` / `browser_get_images` / `browser_vision`
- **What**: Full browser automation. Navigate, interact, scroll, take screenshots, run JS.
- **When**: Web UI testing, form filling, dynamic page content extraction, CAPTCHA solving.
- **Frequency**: 0-5 per session.
- **Limits**: Can be slow to initialize. `.app` TLD blocked by security scanner. `browser_vision` uses auxiliary model.
- **⚠️ Underutilized**: Browser is powerful for web interaction but rarely used compared to curl/terminal.

### `vision_analyze`
- **What**: Load image into conversation for analysis. Native for vision models, falls back to auxiliary model.
- **When**: Screenshots, diagrams, UI mockups, OCR.
- **Frequency**: 0-2 per session.
- **Limits**: Not native for DeepSeek V4 Flash (non-vision model) — uses auxiliary model, adds latency.

---

## 6. Skill Management Tools (Moderate Use)

### `skills_list` / `skill_view` / `skill_manage`
- **What**: List, read, create, edit, delete skills. Skills are procedural memory — reusable approaches for recurring task types.
- **When**: Task matches a skill domain, or after completing a novel complex task that should be saved.
- **Frequency**: 1-5 per session (skill_view at session start, skill_manage occasionally).
- **Pro tips**: `skill_view` before task execution. `skill_manage(action='patch')` to update stale skills immediately.

---

## 7. Task Management

### `todo`
- **What**: Persistent task list for the current session. Create, update, complete, cancel items.
- **When**: Complex multi-step tasks (3+ steps). Tracks progress.
- **Frequency**: 0-1 per session.
- **Limits**: Not cross-session — resets between conversations.

---

## 8. Subprocess Management

### `process`
- **What**: Manage background processes. List, poll, log, wait, kill, write/submit stdin, close.
- **When**: Monitoring long-running builds, interacting with interactive processes.
- **Frequency**: 0-3 per session.
- **Limits**: Only works with processes started via `terminal(background=true)`.

---

## Summary: Usage Patterns

| Tool | Typical Calls/Session | Usage Pattern | Untapped Potential |
|------|----------------------|----------------|-------------------|
| terminal | 10-50 | Heavy | High (multi-repo parallel) |
| execute_code | 5-15 | Heavy | Medium (more complex pipelines) |
| read_file | 10-40 | Heavy | Low |
| search_files | 5-20 | Heavy | Low |
| patch | 5-30 | Heavy | Low |
| write_file | 3-15 | Moderate | Low |
| delegate_task | 0-5 | Light | **Very High** |
| browser_* | 0-5 | Light | **High** |
| session_search | 0-2 | Light | **High** |
| cronjob | 1 active | Light | **High** |
| memory | 0-3 | Moderate | Full — needs pruning |
| clarify | 0-2 | Light | Low |
| skill_manage | 1-2 | Light | Medium (auto-patch old skills) |
