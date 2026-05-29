# Performance & Self-Assessment — Bottlenecks

## Where the System Slows Down

### 1. Sequential Execution of Independent Work

**Symptom:** Multi-repo tasks run repo-by-repo instead of in parallel. A user asks for fixes on forge614 AND husnafe — I fix forge614, report, then start on husnafe.

**Root cause:** `delegate_task` requires conscious overhead. The default path is serial execution. Subagent context must be manually constructed (no memory of parent). There's no auto-parallelization for independent subtasks.

**Cost:** 2-3x wall-clock time on multi-repo tasks. Each session runs longer, consumes more tokens, and delivers results slower.

**Fix:** At task intake, scan for independence boundaries. Different repos → parallel delegation. Different file trees (no overlap) → parallel delegation.

**Evidence:** In one session, fixing 3 issues across 2 repos took 45 minutes sequentially. With parallel delegation, it could have been ~15 minutes wall-clock.

### 2. Memory Capacity Bottleneck

**Symptom:** Memory is 99% full (2,187/2,200 chars). New facts cannot be saved without manual pruning. Every turn pays the token cost of reading back stale entries.

**Root cause:** No auto-compaction, no TTL, no priorities. Memory grows monotonically until full, then blocks.

**Cost:** ~500 tokens of unnecessary context injected every turn (stale entries). Over a 90-turn session: ~45,000 wasted tokens. Also prevents saving new durable facts.

**Fix:** Seasonal pruning. Move pipeline/config details to the build-pipeline skill (where they already mostly live). Keep only user preferences and truly essential environment facts.

### 3. First-Turn Overhead

**Symptom:** First response often takes 10-30 seconds while the system assembles context — loads memory, scans skills, loads matching skills, reads conversation history. For simple questions ("what time is it?"), this is pure overhead.

**Root cause:** Context assembly runs the same pipeline regardless of task complexity. Loading 1-3 skills via `skill_view` reads the full SKILL.md each time.

**Cost:** 5-15 seconds per session startup. Minimal for complex tasks, painful for quick questions.

**Fix:** Could cache skill content in memory for frequently-used skills (build-pipeline, claude-code, linear).

### 4. Browser Initialization Overhead

**Symptom:** First `browser_navigate` call takes 20+ seconds (launch browser, load page, render, snapshot).

**Root cause:** Headless browser starts cold. No persistent browser session.

**Cost:** 20-30 seconds for first page load. Subsequent navigations are faster.

**Fix:** None practical for single-page tasks. For multi-page sessions, the cost amortizes.

### 5. Terminal Output Limits (50KB)

**Symptom:** Long API responses (Linear queries with descriptions, `npm ls`, large git logs) are silently truncated at 50KB.

**Root cause:** Hard-coded 50KB stdout cap in `tool_output.max_bytes`.

**Cost:** Silent data loss. JSON responses from Linear with 25+ issues including descriptions are truncated mid-stream, causing `JSONDecodeError`. Requires pagination or omitting `description` from collection queries.

**Fix:** Increase `max_bytes` in config, or add proper pagination to API queries.

### 6. execute_code() Environment Isolation

**Symptom:** `execute_code()` Python scripts cannot access shell environment variables. `os.environ.get('VAR')` returns empty. The workaround (`terminal('printenv VAR')`) adds an extra tool call.

**Root cause:** `execute_code()` runs in an isolated subprocess that doesn't inherit the Hermes shell environment.

**Cost:** 1 extra tool call per env var access. For tasks needing 3+ env vars, this adds latency and complexity.

**Fix:** Would need a mechanism to pass env vars to the Python sandbox, or pre-load them before the execute_code block.

## Retry Patterns

| Scenario | Retry Behavior | Outcome |
|----------|---------------|---------|
| API timeout (DeepSeek) | 3 retries, exponential backoff | Usually succeeds on retry |
| npm install EACCES | Not retried (env issue) | Fails consistently until HOME is fixed |
| git push auth failure | Not retried (credential issue) | Fails until remote URL is fixed |
| Build error (TypeScript) | Not retried (fix needed) | Must fix the source code |
| Terminal timeout | Can retry with longer timeout | Usually succeeds |
| Subagent timeout (600s) | Not retried | Must re-delegate |

## Success/Failure Patterns (Recent Runs)

Based on the build pipeline sessions and deployment attempts:

| Operation | Success Rate | Notes |
|-----------|-------------|-------|
| Linear query | ~95% | Failures from .app TLD blocking (fixed with urllib workaround) |
| Git operations | ~99% | Reliable with PAT auth |
| npm install | ~70% | EACCES on HOME/.npm kills ~30% of attempts |
| Next.js build | ~60% | First attempt often fails with Turbopack/TS errors |
| Cloudflare deploy | ~30% | Token/permission issues, then build failures |
| Claude Code delegation | <10% | Auth timed out — OAuth session likely expired |
| Subagent completion | ~80% | Some timeout at 600s |
| Skill loading | ~99% | Reliable |
| Memory save | ~95% | Only fails when at capacity |
