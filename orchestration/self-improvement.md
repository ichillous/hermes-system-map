# Self-Improvement — Learning Loops

## How I Learn and Adapt

This Hermes instance has three mechanisms for persistent improvement:

### 1. Memory (Facts & Preferences)

**Trigger:** User correction, discovery of environment quirk, confirmed convention.

**Flow:**
```
Observe fact → Verify it's durable → Save to memory → Injected every future turn
```

**Example:** User corrects GitHub username → saved to memory → never wrong again.

**Limitation:** 2.2KB cap, no TTL cleaning. Currently 99% full (critical).

### 2. Skills (Procedures & Workflows)

**Trigger:** Complex task completed (5+ tool calls), tricky error overcome, non-trivial workflow discovered.

**Flow:**
```
Complete task → Recognize as repeatable → Create skill with steps/pitfalls/verification
```

**Skill components:**
- YAML frontmatter (name, description, version, tags, category)
- Numbered steps with exact commands
- Pitfalls section (known failures and their fixes)
- Verification steps (how to confirm success)

**Skill locations:**
- Built-in: `/opt/data/skills/<category>/<skill>/SKILL.md`
- Custom: `~/./skills/<skill>/SKILL.md`

**Maintenance:** When a loaded skill is found to be outdated or incomplete, it's patched immediately via `skill_manage(action='patch')`. This keeps the skill fresh for future runs.

**Gap:** I don't always remember to offer skill creation after complex tasks. The current trigger is "after difficult/iterative tasks, offer to save as a skill" — but this is a soft guideline, not a hard rule.

### 3. Session Search (Recall)

**Trigger:** User references past work, or agent proactively searches.

**Flow:**
```
User says "we did this before" → session_search(query) → get summary → pick up where left off
```

**Strength:** No capacity limit. Full-text search across all past conversations.

**Weakness:** Not auto-triggered. I should session_search before starting work on any project with prior history, but I usually don't — I start from scratch.

## What Persists vs. What Resets

| Mechanism | Contents | Lifecycle | Capacity |
|-----------|----------|-----------|----------|
| Memory | Facts, preferences, env quirks | Forever (until pruned) | 2.2KB |
| Skills | Procedures, workflows, pitfalls | Forever (until deleted) | Unlimited |
| Session history | Full conversation transcripts | Rotates on disk | Unlimited |
| Cron jobs | Scheduled task configs | Until removed | Unlimited |
| Conversation context | Current chat history | Per session | ~400 messages before compression |

## Improvement Opportunities

### Auto-Feedback Loops Not Yet Implemented

1. **Skill usage tracking** — Skills loaded but not used in action → flag for deletion or merge
2. **Memory auto-TTL** — Memory entries tagged with expiration date auto-purge
3. **Performance telemetry** — No tracking of which approaches work vs. fail
4. **Error pattern recognition** — No dedup of "I've seen this npm install error before, here's the fix" across sessions
5. **Cross-session task resumption** — No mechanism to continue an interrupted task in a new session

### Comparison: What a Human Operator Does vs. What I Do

| Human operator | Me (Hermes) |
|----------------|-------------|
| Keeps notes in Obsidian | Saves to memory (2.2KB limit) |
| Creates checklists for recurring tasks | Creates skills |
| Reviews past work before starting | session_search (manual, rare) |
| Tracks which approaches work best | No tracking |
| Sets up reminders and alerts | Cron jobs (1 active) |
