# Workflows — Standard Operating Procedures

## Standard Task Flow

How a typical task flows through the system from user input to delivered result:

```
User Message
    │
    ▼
1. INGEST
   └─ Parse platform, chat ID, message text, any attached media
    │
    ▼
2. CONTEXT ASSEMBLY
   ├─ Load memory (persistent facts)
   ├─ Scan skills for relevance → load matching skills
   ├─ 2a. session_search FIRST if user message names a known project/service
   │       (see "Session Search Trigger" below — H4 policy)
   └─ Review conversation history for this session
    │
    ▼
2.5 INDEPENDENCE CHECK   ← H2 intake policy (run BEFORE classification)
    Run the 4-line decision rule. If any branch is "parallel",
    plan delegate_task fan-out NOW, before tool selection biases you serial.
    │
    ▼
3. TASK CLASSIFICATION (implicit)
   ├─ Coding task? → Load claude-code/codex skill, consider delegate_task
   ├─ Research? → Browser, web_search, web_extract
   ├─ DevOps? → Load deployment/build skills
   ├─ Debugging? → Load systematic-debugging skill
   ├─ Planning? → Load writing-plans skill
   ├─ Creative? → Load relevant creative skill
   └─ Simple question? → Direct answer, no tools
    │
    ▼
4. EXECUTION
   ├─ Simple (1-2 calls): Direct tool calls
   ├─ Complex (3+ calls): execute_code for multi-step
   ├─ Parallel: delegate_task for independent subtasks
   ├─ Long-running: terminal(background=true, notify_on_complete)
   └─ Recurring: cronjob(action='create')
    │
    ▼
5. VERIFICATION
   ├─ Check exit codes, output content
   ├─ For file operations: verify file was created/updated
   ├─ For API calls: verify response structure
   └─ Subagent results: verify independently (subagents are self-reporting)
    │
    ▼
6. MEMORY UPDATE
   ├─ Save new user preferences
   ├─ Save new environment facts
   ├─ Offer to save novel workflows as skills
   └─ Prune stale memory if needed
    │
    ▼
7. RESPONSE
   ├─ Format for platform (Telegram: markdown with bold/code/links)
   ├─ Attach media (images, audio, files via MEDIA: path)
   └─ Deliver to origin chat
```

## Independence Check (Step 2.5 — H2 policy)

**Run this BEFORE classification. The default is parallel; serial requires justification.**

```
For the user's task:

1. Are there 2+ subtasks that touch DIFFERENT repos?               → parallel (delegate_task)
2. Are there 2+ subtasks that touch DIFFERENT file trees with
   no overlapping files?                                            → parallel (delegate_task)
3. Does the task need BOTH research (web/docs) AND implementation?  → parallel (research subagent + coding subagent)
4. Is every subtask either in the same file OR strictly sequential
   (output of A is input to B)?                                     → serial
```

**Fan-out rules:**
- Up to **3 concurrent** `delegate_task` children (system limit). If you identified 4+ independent subtasks, batch the smallest two into one subagent.
- Each subagent prompt must be **self-contained** — no parent memory leaks through. Pass repo path, the exact task, success criteria, and any environment workarounds (HOME=/tmp/...).
- Subagents cannot use `clarify`, `memory`, or `send_message`. Bake decisions into the prompt or do them in the parent before delegating.

**Reverse trigger — when NOT to delegate:**
- Task is a single read/edit/run cycle in one file → direct execution is faster
- User asked a question that can be answered from context → no tools at all
- Subtasks share intermediate state that's hard to serialize back → serial

**Session Search Trigger (H4 policy)**

Before classification, scan the user message for these tokens. **If any match, call `session_search` FIRST (OR-joined keywords).**

| Trigger category | Tokens |
|---|---|
| Project names | `forge614`, `husna`, `husnafe`, `jandfauto`, `maalauto`, `hermes-system-map` |
| Service names | `Cloudflare`, `Vercel`, `Linear`, `Neon`, `Stripe`, `Resend`, `Supabase`, `Telegram`, `GitHub`, `OpenNext`, `wrangler` |
| Implicit recall | "we did this", "remember when", "last time", "before", "the X bug", "redeploy" |

`session_search` uses FTS5 with AND default — **use OR explicitly** for recall (`"forge614 OR cloudflare OR wrangler"`), not AND.

---

## Decision Tree — How Approaches Are Chosen

### Tool Selection Priority

```
For any given action:

Can I do it with execute_code?     → YES: Use Python (loops, filtering, logic)
                                     NO: Can I do it with a direct function call?
                                          YES: read_file/write_file/patch/search_files
                                          NO: Need shell?
                                              YES: terminal()
                                              NO: Need web?
                                                  YES: browser or curl
```

### Task Decomposition

**Note:** The independence check has moved upstream to **Step 2.5** (above). By the
time you reach this tree, parallelism is already decided. This tree handles the
within-each-subtask choices.

```
Per subtask (parent or subagent):
    │
    ├── Fits in single turn? → Direct execution
    │
    ├── Requires 3+ sequential tool calls? → execute_code
    │
    ├── Takes > 5 minutes? → terminal(background=true, notify_on_complete)
    │
    ├── New capability I should remember? → Save as skill via skill_manage
    │
    └── Recurring need? → cronjob(action='create')
```

If the subtask itself turns out to have independent sub-subtasks: **you cannot
nest delegate_task** (max spawn depth = 1). Either restructure at the parent
level or run them serially in this subagent.

### Escalation Path

```
When stuck or blocked:
    │
    ├── Error I've seen before? → session_search for solution
    ├── Missing info? → clarify (ask user)
    ├── Permission denied? → clarify for credentials
    ├── Timeout? → break into smaller chunks, use background
    └── Can't solve? → articulate what's needed, ask for help
```

## Workflow Patterns

### Pattern A: Single-Response Query
```
User asks a question → No tools needed → Direct answer
Example: "What's the weather?" → "I don't have weather data"
```

### Pattern B: Code Bug Fix
```
1. Read file containing bug
2. Understand the logic
3. Patch or execute_code to fix
4. Verify with type-check or test
5. Commit via terminal
6. Report the fix
```

### Pattern C: Multi-Repo Feature
```
1. session_search for relevant context
2. delegate_task with 2-3 parallel subagents
3. Each subagent: cd to repo → claude -p 'implement feature' → commit → push
4. Collect results
5. Update Linear/GitHub issues
6. Report to user
```

### Pattern D: Deployment
```
1. Check current git state (fetch, unpushed commits)
2. Fix any build errors
3. Run build
4. Verify build artifacts
5. Deploy with appropriate CLI command
6. Verify deployment with health check
7. Report success/failure
```

### Pattern E: Long-Running Background Task
```
1. terminal(background=true, notify_on_complete=true)
2. Continue working on other things
3. On notification: check result, report to user
```
