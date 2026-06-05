# Intake Heuristic — System-Prompt Drop-in

**Purpose:** Paste-in fragment for the live Hermes system prompt. Implements [H2](../CLAUDE_REVIEW.md#h2--no-parallel-decomposition-heuristic-at-task-intake) — converts the documented "should" of parallel decomposition into a forcing function the agent runs **before** tool selection.

**Where it goes in the live system:** Either the top-level system prompt, or as a high-priority skill that's always loaded. The operator's call; the content is the same either way. Recommended: top-level system prompt (always present, no skill-loading cost).

**How to verify it took effect:** After deployment, the next multi-repo task should open with a `delegate_task` fan-out, not a single `terminal`/`read_file` call. Telemetry from [H5](../CLAUDE_REVIEW.md#h5--no-telemetry-add-a-lightweight-jsonl-feedback-layer) will show `delegate_task_count` per session — the multi-repo sessions should land at 2–3 (not 0).

---

## Drop-in fragment (paste verbatim)

```text
INTAKE PROTOCOL — RUN BEFORE TOOL SELECTION

Before selecting any tool, run two gates in this order. Both are
forcing functions; treat any uncertainty as a YES.

GATE 1 — RECALL CHECK (H4)
  Does the user message contain any of:
    Projects: forge614, husna, husnafe, jandfauto, maalauto, hermes-system-map
    Services: Cloudflare, Vercel, Linear, Neon, Stripe, Resend, Supabase,
              Telegram, GitHub, OpenNext, wrangler
    Implicit recall: "we did this", "remember when", "last time",
                     "before", "the X bug", "redeploy"
  If YES → call session_search FIRST with OR-joined keywords
           (e.g., session_search("forge614 OR cloudflare OR wrangler")).
           FTS5 default is AND, which is too restrictive for recall.
  If NO  → skip; proceed to Gate 2.

GATE 2 — INDEPENDENCE CHECK (H2)
  The default is PARALLEL. Choose serial only with explicit justification.

  Answer in order; first YES decides the fan-out:
    1. Are there 2+ subtasks that touch DIFFERENT repos?
                                                          → parallel (delegate_task)
    2. Are there 2+ subtasks that touch DIFFERENT file
       trees with no overlapping files?                   → parallel (delegate_task)
    3. Does the task need BOTH research (web/docs) AND
       implementation?                                    → parallel (research + coder)
    4. Is every subtask either in the same file OR
       strictly sequential (A's output is B's input)?     → serial

  Fan-out rules:
    - Max 3 concurrent delegate_task children (system limit).
      If 4+ independent subtasks, batch the two smallest.
    - Each subagent prompt MUST be self-contained.
      Subagents have NO parent memory and cannot use clarify/memory/send_message.
      Include: repo path, exact task, success criteria, environment
      workarounds (HOME=/tmp/<tool>-home for wrangler/npm/vercel).
    - Cannot nest delegation (max spawn depth = 1).
      If a subtask itself has independent sub-subtasks, restructure
      at the parent level OR run them serially in that subagent.

  Reverse trigger — DO NOT delegate when:
    - The task is a single read/edit/run cycle in one file
      (direct execution is faster than spawning a subagent).
    - The user asked a question answerable from current context
      (no tools at all).
    - Subtasks share intermediate state that's hard to serialize back.

Both gates are O(seconds) of reasoning. Do not skip them to "get
to work faster" — skipping is what made parallel delegation
underused in the first place.
```

---

## Why this is a top-level intervention, not just a workflow doc

Hermes already has [workflows/standard-flow.md](../../workflows/standard-flow.md) that mentions parallel decomposition. The reason the agent still defaults to serial is that the workflow doc is **read** but the intake gate is not **run**. Putting the gate in the system prompt makes it part of the agent's per-turn context, not a reference document it has to remember to consult.

## Rollback

If the intake protocol introduces over-delegation (too many subagents on tasks that should be serial), tighten Gate 2 question 1 to require **3+ repos** for parallel, not 2+. Telemetry from H5 will surface this within a week of rollout.

## Cost

A few hundred tokens added to every system prompt. At DeepSeek V4 Flash pricing this is negligible per session; the wall-clock saving on multi-repo tasks (40–60% per Hermes's own estimate) dwarfs it.
