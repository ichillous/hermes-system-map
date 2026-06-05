# Deploy Runbook — Hermes Dispatcher on the Hostinger VPS

> How to install and run the coordinator-first dispatcher loop on the live Hermes host.
> Companion: [orchestrator-profile.md](./orchestrator-profile.md), [dispatcher.md](./dispatcher.md),
> [worker-spec.md](./worker-spec.md). Reconciles with [../workflows/deployment.md](../workflows/deployment.md)
> and the M3 environment pitfalls.

## Prerequisites on the VPS

| Need | Check | Notes |
|---|---|---|
| Node 20.x | `node -v` | already present (20.19.2) |
| Claude Code CLI | `claude --version` | the ACP worker binary; must be authenticated (`ANTHROPIC_API_KEY`). See M1 in CLAUDE_REVIEW for the path issue. |
| `jq` | `jq --version` | dispatcher parses board.jsonl |
| git ≥ 2.40 | `git --version` | needs `git worktree` |
| The workspace | `~/dev/hermes` cloned, child repos present | each child repo authenticated to its GitHub remote |
| Harness | `~/dev/hermes/.claude/` present | hooks executable: `chmod +x ~/dev/hermes/.claude/hooks/*.sh` |

## Required env (`/opt/data/.env`, loaded at startup — never commit)

```
ANTHROPIC_API_KEY=...        # Claude Code workers
GITHUB_TOKEN=...             # push/PR from lanes + MCP github
SUPABASE_ACCESS_TOKEN=...    # MCP supabase (read-only)
# per-deploy-target creds, only on the host that deploys:
VERCEL_TOKEN=...             # husnafe, nextjs-with-supabase
CLOUDFLARE_API_TOKEN=...     # forge614-next (wrangler/OpenNext)
# AWS creds via the Amplify-connected GitHub app for J-and-F
```

Missing a credential is non-fatal: the affected card goes to `Blocked`, not the whole loop.

## Install

```bash
cd ~/dev/hermes
chmod +x .claude/hooks/*.sh
mkdir -p /opt/data/kanban && : > /opt/data/kanban/board.jsonl   # empty board
# seed from the schema's seed[] if desired:
jq -c '.seed[]' hermes-system-map/orchestration/kanban-schema.json >> /opt/data/kanban/board.jsonl
```

## Run the dispatcher loop

Option A — Hermes cron (recommended): register `dispatcher.sh` as a `no_agent: true` cron firing every 1–2 min. Pure shell, no token cost; it only spends tokens when it spawns a worker.

Option B — systemd timer:
```ini
# /etc/systemd/system/hermes-dispatch.service  (Type=oneshot, ExecStart=/usr/bin/bash %h/dev/hermes/hermes-system-map/orchestration/dispatcher.sh)
# /etc/systemd/system/hermes-dispatch.timer    (OnUnitActiveSec=90s)
```
`systemctl --user enable --now hermes-dispatch.timer`

## Verify it's working

1. A `Ready` card moves to `Doing` within one tick; a `.lanes/<id>` worktree appears.
2. On worker exit, `.agent/verifier-<repo>.json` is written; card → `Review`.
3. A PASS card is cherry-picked to trunk and → `Done`; its worktree/branch are removed.
4. `tail .agent/blocked.log` shows any deny-list blocks (expected: zero in normal runs).

## Rollback

- **Stop dispatching:** disable the cron/timer. In-flight lanes finish; no new ones start.
- **Undo a bad lane merge:** `git -C <repo> revert <commit>` (never force-push a protected branch — the deny-list blocks it anyway).
- **Reset the board:** keep a dated copy (`cp board.jsonl board.$(date +%s).bak`) before edits; restore to roll back card state.
- **Disable auto-commit globally:** `export HERMES_AUTOCOMMIT=0` in the worker env.
