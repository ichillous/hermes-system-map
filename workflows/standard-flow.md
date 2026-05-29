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
   ├─ session_search if project/topic has prior history
   └─ Review conversation history for this session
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

```
Task received
    │
    ├── Fits in single turn? → Direct execution
    │
    ├── Requires 3+ sequential tool calls? → execute_code
    │
    ├── Has independent subtasks? → delegate_task (parallel)
    │   └─ Check: do they touch different repos? Different files? Different concerns?
    │
    ├── Takes > 5 minutes? → terminal(background=true, notify_on_complete)
    │
    ├── New capability I should remember? → Save as skill via skill_manage
    │
    └── Recurring need? → cronjob(action='create')
```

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
