# Harness — the local Claude Code autonomy layer

This directory is the **canonical, version-controlled source** of the Claude Code
autonomy harness that runs the Hermes *execution* plane: isolated worker lanes that
implement one task at a time behind deterministic safety gates. The cloud Hermes
orchestrator (DeepSeek V4 Flash, documented elsewhere in this repo) is the *planning*
plane; this harness is what actually touches the code.

> **Source of truth vs. installed instance.** This `harness/` is the canonical copy.
> A workspace *installs* it by placing `harness/claude/` at `<workspace>/.claude/`.
> The original development workspace (`~/dev/hermes/.claude`) is one such instance;
> keep this copy authoritative and re-install from here.

## Layout

```
harness/
├── claude/
│   ├── settings.json          # wires the 3 hooks + permissions.deny (portable: uses $CLAUDE_PROJECT_DIR)
│   ├── hooks/
│   │   ├── deny-irreversibles.sh   # PreToolUse hard-block of the 5 irreversibles (42/42 tested)
│   │   ├── auto-commit.sh          # PostToolUse checkpoint after every edit (rollback points)
│   │   ├── verify.sh               # Stop/SubagentStop advisory verifier → .agent/verifier-<repo>.json
│   │   ├── _run_tests.py           # deny-list test battery runner
│   │   └── _test_cases.tsv         # 42 block/allow cases (incl. compound-command precision)
│   ├── agents/                # planner · codebase-researcher · implementer · verifier
│   └── skills/                # 8 docs-as-code generators (adr-writer, c4-structurizr, erd-generator, …)
├── plan.md                    # operating charter + autonomy posture + risk register
├── feature_list.json          # sequenced backlog / acceptance gates
└── mcp.json                   # lean MCP server set (GitHub, Supabase, Filesystem, Playwright)
```

## Safety model (why this is safe to run with `--dangerously-skip-permissions`)

Full autonomy with **two free nets** plus **one gate**:

1. **Deny-list (PreToolUse, hard-block).** Blocks *only* the five irreversibles and
   nothing else — `rm -rf` outside the workspace, force-push to a protected branch,
   destructive prod SQL, deleting secrets/`.env*`/memory stores, and prod deploy
   without a PASS verdict. Exit code 2 = hard block; fires even under bypass mode.
   Every block is logged to `.agent/blocked.log`. Verified by a **42-case battery**
   (`python3 claude/hooks/_run_tests.py` → `42 passed, 0 failed`).
2. **Auto-commit (PostToolUse).** Commits after every edit so there is always a
   rollback point. Kill switch: `HERMES_AUTOCOMMIT=0`.
3. **Advisory verifier (Stop/SubagentStop).** Runs typecheck + build + tests (lint is
   advisory, recorded but non-gating) and writes a PASS/FAIL verdict. It **never blocks
   the loop** — it only gates prod deploys: the deny-list refuses a deploy unless that
   repo's most recent verdict is exactly `PASS`. Portable timeout (`timeout`/`gtimeout`,
   or unbounded on a stock macOS) so it can never false-FAIL itself closed.

The full charter (the five irreversibles verbatim, the autonomy posture, the risk
register with 1st/2nd/3rd-order effects) is in [`plan.md`](./plan.md).

## Install into a workspace

```sh
# from this directory, install into a target workspace root:
bash install.sh /path/to/workspace        # symlinks (default) — edits here propagate
bash install.sh /path/to/workspace --copy  # copies instead of symlinks

# then verify the deny-list before trusting it:
python3 /path/to/workspace/.claude/hooks/_run_tests.py   # expect: 42 passed, 0 failed
```

Hooks reference `$CLAUDE_PROJECT_DIR` (set by Claude Code to the workspace root) and the
`WORKSPACE` boundary derives from it (`${CLAUDE_PROJECT_DIR:-…}`), so the harness is
workspace-portable — no path edits required.

## Relationship to the rest of this repo

- [`../docs/architecture/unified-architecture.md`](../docs/architecture/unified-architecture.md) — how this harness fits the cloud↔Linear↔local control plane.
- [`../assessment/CLAUDE_REVIEW.md`](../assessment/CLAUDE_REVIEW.md) — the architecture review this harness partly realizes.
- [`../orchestration/`](../orchestration/) — how the cloud orchestrator dispatches work onto lanes like these.
