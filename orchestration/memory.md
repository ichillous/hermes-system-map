# Memory & State Management

## Memory Architecture

```
┌─────────────────────────────────────────────┐
│           Persistent Memory Store            │
│  Capacity: 2,200 chars (target ≤50% used)    │
│  Injected into EVERY turn of EVERY session   │
├─────────────────────────────────────────────┤
│  Target: 'user'  → User profile, preferences │
│  Target: 'memory' → Environment facts only:  │
│                      paths that won't move,  │
│                      single-line workarounds,│
│                      enforceable defaults    │
└─────────────────────────────────────────────┘
```

**Current state (2 targets, 99% full — must prune):**

### `memory` (~2,187 chars)
- Hermes Agent install path and venv activation
- Telegram gateway token configuration requirement
- Orchestration system: `hermes orchestrate run` CLI, projects.yaml path, state dir, supported backends *(move to `hermes-agent` skill)*
- GitHub username and repo inventory (forge614-next, husna, husnafe)
- File corruption detection pattern (`cat -n` line numbers in source) *(move to `systematic-debugging` skill as pitfall)*
- Cloudflare account/zone IDs, worker name, Vercel HOME workaround
- Neon database connection details
- Skill metadata: category paths, usage patterns *(move to `hermes-agent` skill)*

### `user` (~618 chars)
- Email: isiah.chillous@gmail.com
- Platform: multi-tenant auto-dealer SaaS (Forge 614)
- Projects: forge614-next (Next.js → Cloudflare Workers), husna (Next.js/Prisma), husnafe (Vite/React → Vercel)
- Sub-projects: jandfauto, maalauto (Supabase instances)
- Services: Cloudflare Workers, Vercel, Neon Postgres, Supabase, Stripe, Google OAuth, Resend
- Communication style: direct, "just create it"

---

## Memory Write Decision Rule (MUST RUN BEFORE EVERY `memory` WRITE)

Run these questions in order. The first **NO** sends the content somewhere else. Only content that survives **all four** belongs in `memory`.

1. **Will this still be true in 30 days?**
   - NO → it's session-state. Use the conversation, not memory.
2. **Is it a single declarative fact, not a procedure?**
   - NO → it's a workflow. Use a **skill** (`skill_manage(action='create' or 'patch')`).
3. **Will it prevent a user correction or wasted tool call on a future turn?**
   - NO → it's trivia. Save the tokens.
4. **Is it under ~120 characters?**
   - NO → either split it into multiple smaller facts, or it's actually a procedure → use a skill.

### Hard MUST NOTs

These NEVER go in memory. No exceptions:

- ❌ Task progress (`"Phase 2 done"`, `"submitted PR #47"`, `"fixed CRM bug"`)
- ❌ Procedural knowledge of 3+ steps (those are **skills**)
- ❌ Identifiers that rotate (PR numbers, issue IDs, commit SHAs, ephemeral URLs)
- ❌ Error messages from transient failures
- ❌ Anything already captured in a loaded skill (don't duplicate — the skill is authoritative)
- ❌ One-shot remediation records (`"deleted 124 corrupted files on 2026-04-12"`)
- ❌ Imperative instructions (`"Always be concise"`) — write the fact (`"User prefers concise responses"`) or put the directive in the system prompt

### Good vs. bad examples

| Good (write to memory) | Bad (do NOT write) | Why |
|---|---|---|
| `User prefers concise responses` | `Always respond concisely` | Declarative fact, not imperative |
| `Wrangler/npm need HOME=/tmp/<tool>-home (EACCES on ~/.config)` | `Fixed wrangler build by setting HOME` | Persistent env fact, not a task record |
| `Linear teams: FORG (Forge614), HUS (Husna)` | `Queried Linear and got 14 issues` | Stable identifier vs. transient query result |
| `.app TLD blocked in terminal(); use urllib in execute_code()` | `Curl to api.deepseek.app failed` | Workaround pattern vs. single error |

---

## Capacity Target & Pruning Policy

**Target utilization: ≤50% (≤1,100 chars).** This leaves headroom for new durable facts without hitting the 99% wall again.

When `memory` exceeds 75% (1,650 chars), the agent **must prune before adding new content**. Run this checklist:

1. **Promote to skill.** Any procedural content gets moved to a skill via `skill_manage(action='patch')`. The `build-pipeline` and `hermes-agent` skills are the most likely homes.
2. **Consolidate.** Multiple lines describing the same fact collapse to one (e.g., "Multi-tenant auto-dealer SaaS, projects: forge614-next [CF Workers], husna [Next/Prisma], husnafe [Vite→Vercel], with jandfauto/maalauto on Supabase" replaces five separate project lines).
3. **Delete stale.** Anything that fails the **Memory Write Decision Rule** retroactively.
4. **Quarterly compaction.** A scheduled cron job (see [scheduling.md](./scheduling.md) → `memory-audit`) reports the longest entries and any entries that haven't matched a `session_search` query in 90 days — those are candidates for skill migration or deletion.

### Concrete prune plan (apply during H1 rollout)

| Current entry | Action | Destination |
|---|---|---|
| Hermes install path / venv activation | Promote | `hermes-agent` skill |
| `hermes orchestrate run` CLI, projects.yaml, state dir, backends | Promote | `hermes-agent` skill |
| File-corruption `cat -n` pattern detection | Promote | `systematic-debugging` skill (pitfalls section) |
| Skill metadata: category paths, usage patterns | Promote | `hermes-agent` skill |
| Cloudflare account/zone IDs + worker name | Keep | memory (stable env fact) |
| Neon connection details | Keep | memory (stable env fact) |
| GitHub username + repo inventory | Consolidate to one line | memory |
| Telegram bot token requirement | Promote | `hermes-agent` skill |
| Vercel HOME workaround | Generalize | memory: `Wrangler/npm/Vercel need HOME=/tmp/<tool>-home (EACCES on ~/.config and ~/.npm)` |

After the prune, **add these new declarative defaults** in the freed space (they reinforce H2 and H4):

- `Default to delegate_task at task intake when work spans repos/file-trees; serial only if interdependent.`
- `On project/service names (forge614/husna/husnafe/jandfauto/maalauto, Cloudflare/Vercel/Linear/Neon/Stripe/Resend), session_search FIRST (OR-joined keywords) before tool selection.`

---

## What Gets Stored vs. What Doesn't

### ✅ Stored in Memory (Durable Facts)
- User preferences and recurring corrections
- Environment paths, versions, tool constraints
- Project structures and conventions (one-line summary)
- Authorization patterns (which keys live where)
- **Forcing-function defaults** (e.g., the parallel-decomposition and session-search rules above)

### ❌ NOT Stored (Session-Local or Temporary)
- Task progress and TODO state
- PR numbers, issue IDs, commit SHAs
- "Fixed bug X" or "submitted PR Y" — these expire
- Temporary file paths from current session
- Error messages from transient failures

### 📚 Stored as Skills (Procedural Knowledge)
Workflows and approaches that span 3+ steps:
- Build pipeline execution
- Cloudflare deployment steps
- Linear API query patterns
- GitHub PR workflows
- Debugging procedures
- TDD cycles

(See [self-improvement.md](./self-improvement.md) for the skill lifecycle.)

---

## Session Search (Alternative Recall, No Capacity Limit)

For facts that don't fit in memory — or for episodic context (what we tried last time) — use `session_search`:
- Full-text FTS5 search across ALL past conversations
- Returns LLM-generated summaries of matching sessions
- No capacity limit
- **OR between keywords** (FTS5 defaults to AND, which is too restrictive for recall)

**H4 policy:** session_search is now an enforced **first step** when the user message names a known project or service. See [workflows/standard-flow.md](../workflows/standard-flow.md) §2a.
