# Dispatcher Loop

> Pulls `Ready` cards from the [Hermes Kanban](./kanban-schema.json) and runs each as an
> isolated Claude Code [worker lane](./worker-spec.md). Honors the live constraints:
> **≤3 concurrent workers** (delegate_task ceiling) and **spawn depth 1** (no nested delegation).

## Loop (pseudocode)

```
every TICK (e.g. 60s, or cron-driven):
  promote: for card in Backlog where all(depends are Done): card.column = Ready
  capacity = 3 - count(cards where column == Doing)
  for card in top(Ready, by priority, limit=capacity):
      worktree = git -C <repo> worktree add ../.lanes/<card.id> -b lane/<card.id>
      card.column = Doing; card.worktree = worktree; card.updated = now
      spawn ACP worker (claude -p) with: card + worker-spec + model override
            cwd = worktree, env carries HERMES_AUTOCOMMIT=1
      on worker exit:
          run advisory verifier: verify.sh <repo> --full  (in the worktree)
          card.verdict = verdict; card.column = Review
  reap Review:
      if verdict == PASS and acceptance met:
          cherry-pick lane commit -> trunk; card.commit = <hash>; card.column = Done
          git worktree remove; git branch -D lane/<card.id>
      elif blocked (deny-list gate / missing cred / 3 same-cause fails):
          card.column = Blocked; notify operator
      else:
          send fix instructions back to the same worker (ACP resume), bounded retries
```

## Rules

- **WIP = 3** on `Doing` — the platform ceiling. Excess `Ready` cards wait.
- **One worktree per card** keeps lanes from colliding on the working tree; the worker's Branch Guard keeps trunk HEAD still.
- **Verifier is advisory** — a FAIL routes the card to fixes or `Blocked`, it never crashes the loop.
- **Deploy cards** require an explicit `verify.sh <repo> --full` → PASS step inside the lane before any deploy command; the deny-list blocks the deploy otherwise.
- **Idempotent** — re-running a tick must not double-spawn; key on `card.id` + `column`.

## `dispatcher.sh` sketch (script-only, no LLM cost for the loop itself)

```bash
#!/usr/bin/env bash
set -euo pipefail
BOARD=/opt/data/kanban/board.jsonl
WS=~/dev/hermes
ready=$(jq -c 'select(.column=="Ready")' "$BOARD" | jq -s 'sort_by(.priority)')
doing=$(jq -c 'select(.column=="Doing")' "$BOARD" | jq -s 'length')
cap=$(( 3 - doing )); [ "$cap" -lt 0 ] && cap=0
echo "$ready" | jq -c ".[:$cap][]" | while read -r card; do
  id=$(jq -r .id <<<"$card"); repo=$(jq -r .repo <<<"$card"); model=$(jq -r .model <<<"$card")
  wt="$WS/.lanes/$id"
  git -C "$WS/$repo" worktree add "$wt" -b "lane/$id" 2>/dev/null || true
  # dispatch the worker (ACP). Prompt = card + worker-spec; cwd = worktree.
  ( cd "$wt" && HERMES_AUTOCOMMIT=1 claude -p "$(cat "$WS/hermes-system-map/orchestration/worker-spec.md")\n\nCARD:\n$card" --model "$model" ) \
    && bash "$WS/.claude/hooks/verify.sh" "$repo" --full
  # update board.jsonl: column -> Review, attach verdict  (left to the producer)
done
```

The dispatcher itself is a `no_agent` cron in Hermes terms — pure shell, no token cost. The LLM cost is in the worker lanes it spawns.
