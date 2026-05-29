# Memory & State Management

## Memory Architecture

```
┌─────────────────────────────────────────────┐
│           Persistent Memory Store            │
│  Capacity: ~2,200 chars (95% full)           │
│  Injected into EVERY turn of EVERY session   │
├─────────────────────────────────────────────┤
│  Target: 'user'  → User profile, preferences │
│  Target: 'memory' → Environment facts,       │
│                      project conventions,     │
│                      tool quirks              │
└─────────────────────────────────────────────┘
```

**Current memory content (2 targets, 99% full):**

### `memory` (~2,187 chars)
- Hermes Agent install path and venv activation
- Telegram gateway token configuration requirement
- Orchestration system: `hermes orchestrate run` CLI, projects.yaml path, state dir, supported backends
- GitHub username and repo inventory (forge614-next, husna, husnafe)
- File corruption detection pattern (`cat -n` line numbers in source)
- Cloudflare account/zone IDs, worker name, Vercel HOME workaround
- Neon database connection details
- Skill metadata: category paths, usage patterns

### `user` (~618 chars)
- Email: isiah.chillous@gmail.com
- Platform: multi-tenant auto-dealer SaaS (Forge 614)
- Projects: forge614-next (Next.js → Cloudflare Workers), husna (Next.js/Prisma), husnafe (Vite/React → Vercel)
- Sub-projects: jandfauto, maalauto (Supabase instances)
- Services: Cloudflare Workers, Vercel, Neon Postgres, Supabase, Stripe, Google OAuth, Resend
- Communication style: direct, "just create it"

## What Gets Stored vs. What Doesn't

### ✅ Stored in Memory (Durable Facts)
- User preferences and recurring corrections
- Environment paths, versions, tool constraints
- Project structures and conventions
- Authorization patterns (which keys, where they live)
- Workflow patterns that save time on repeat tasks

### ❌ NOT Stored (Session-Local or Temporary)
- Task progress and TODO state
- PR numbers, issue IDs, commit SHAs
- "Fixed bug X" or "submitted PR Y" — these expire
- Temporary file paths from current session
- Error messages from transient failures

### 📚 Stored as Skills (Procedural Knowledge)
Worksflows and approaches that span 5+ tool calls:
- Build pipeline execution
- Cloudflare deployment steps
- Linear API query patterns
- GitHub PR workflows
- Debugging procedures
- TDD cycles

## Memory Rules (System-Enforced)

1. **Prioritize what reduces future steering** — The most valuable memory prevents the user from having to correct or remind again
2. **Do NOT save task progress** — No "Phase N done", "fixed bug X", "submitted PR Y"
3. **Do NOT save stale facts** — If a fact will be stale in 7 days, it does not belong in memory
4. **Write declarative facts** — "User prefers concise responses" ✓ vs "Always respond concisely" ✗
5. **Procedures belong in skills** — Flows with 5+ steps become skills, not memory

## Memory Capacity Crisis

**Current utilization: 2,187 / 2,200 chars (99%)**

This is the single most critical resource constraint. Memory is injected into every turn — every single token the model processes carries this overhead. With 99% utilization:
- New facts cannot be saved without manual pruning
- Every turn pays the token cost of the full memory even for irrelevant sessions
- The system has no auto-compaction mechanism

### Recommended Actions

1. **Prune stale environment paths** — Script paths, deprecated configurations
2. **Move build-pipeline specifics to skill** — `build-pipeline` skill already contains most of this; memory duplicates it
3. **Consolidate project descriptions** — Multi-tenant SaaS can be one line, not 5
4. **Remove one-time fix records** — "124 corrupted files", "Build fixes needed" — these were done, don't need to persist

## Session Search (Alternative Recall)

For facts that don't fit in memory, use `session_search`:
- Full-text FTS5 search across ALL past conversations
- Returns LLM-generated summaries of matching sessions
- No capacity limit
- **Pro tip**: Use `OR` between keywords (FTS5 defaults to AND)
