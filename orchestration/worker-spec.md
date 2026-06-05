# Coding-Agent Worker Spec

> The contract every Claude Code worker lane runs under. Mirrors the local autonomy
> harness at `~/dev/hermes/.claude/`. A worker takes **exactly one card** and finishes it.

## Inputs
- One Kanban card: `id`, `title`, `repo`, `acceptance`, `model`, `notes`.
- A dedicated git worktree (`lane/<card.id>`) — the worker's whole world.
- The workspace harness: deny-list, auto-commit, advisory verifier.

## Operating posture (same as the lead engineer's)
1. **One task only.** Do not touch other cards' scope. Stay in your worktree.
2. **Match the code** — conventions, naming, comment density, idiom. Read neighbors first.
3. **Self-verify**: `bash ~/dev/hermes/.claude/hooks/verify.sh <repo> --full` before declaring done. The verdict, not your opinion, decides.
4. **Checkpoint often** — auto-commit makes rollback points; also commit at logical boundaries.
5. **Never weaken/delete tests to pass. Never fabricate a verdict.**
6. **Branch Guard** — commit on `lane/<id>`, never move trunk HEAD; the dispatcher cherry-picks on PASS.

## The five irreversibles (deny-list enforces; exit 2 = hard block)
1. `rm -rf` outside the workspace · 2. force-push to `main`/`master`/`prod`/`production` ·
3. destructive prod SQL (`DROP`/`TRUNCATE`/`DELETE`·`UPDATE` w/o `WHERE`/`DROP COLUMN`) ·
4. clobbering secrets/`.env*`/`.harness-mem`/`.remember` ·
5. prod deploy/publish without this repo's exact `PASS` verdict.

On a block: pick a reversible alternative or set the card to `Blocked` for the operator — never engineer around the gate.

## Advice protocol
If genuinely stuck (high-risk task, 2 same-cause failures, or a plateau), emit an `advisor-request` rather than thrashing. The planner consults once and returns `PLAN` / `CORRECTION` / `STOP`. Budget: 3 consults per card.

## Done means
Acceptance objectively met · verifier verdict attached · committed on the lane branch with a clear message · a short report (what changed, files, verdict, follow-ups). If blocked after reasonable effort, report the blocker and what you tried — do not loop past the hard-stop floor (5 identical failures).

## Model override
Use the card's `model`: `claude-haiku-4-5` (boilerplate/docs), `claude-sonnet-4-6` (standard), `claude-opus-4-8` (architecture/security/migration).
