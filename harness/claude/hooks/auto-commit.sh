#!/usr/bin/env bash
# auto-commit.sh — PostToolUse(Edit|Write|MultiEdit|NotebookEdit) checkpoint.
# Commits the changed file's enclosing git repo to create a rollback point after
# every meaningful change (plan.md §5d). Repo-aware: resolves the nearest .git
# from the edited file, so it Just Works whether the edit lands in a child repo
# or the workspace meta-repo. ALWAYS exits 0 (fail-open) — a checkpoint failure
# must never block the agent loop.
#
# Kill switch: export HERMES_AUTOCOMMIT=0
set -uo pipefail

[ "${HERMES_AUTOCOMMIT:-1}" = "0" ] && exit 0

WORKSPACE="${CLAUDE_PROJECT_DIR:-/Users/isiahchillous/dev/hermes}"
LOG="$WORKSPACE/.agent/autocommit.log"
mkdir -p "$WORKSPACE/.agent" 2>/dev/null || true

INPUT="$(cat 2>/dev/null || true)"
FILE="$(python3 - "$INPUT" <<'PY' 2>/dev/null
import json, sys
try:
    d = json.loads(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].strip() else {}
except Exception:
    d = {}
ti = d.get("tool_input", {}) or {}
print(ti.get("file_path", "") or ti.get("path", "") or "")
PY
)"

[ -z "$FILE" ] && exit 0
DIR="$(dirname "$FILE")"
[ -d "$DIR" ] || exit 0

# Resolve enclosing git repo of the edited file (NOT the cwd).
TOP="$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null || true)"
[ -z "$TOP" ] && exit 0   # not in a git repo (shouldn't happen once meta-repo exists)

# Never auto-commit charter-protected stores even if somehow inside a repo.
case "$FILE" in
  *"/.harness-mem/"*|*"/.remember/"*) exit 0 ;;
  *"/.env"|*"/.env."*) exit 0 ;;
esac

REL="${FILE#$TOP/}"
# Stage everything in THIS repo only, then commit. Fail-open on every step.
if git -C "$TOP" add -A 2>>"$LOG"; then
  if ! git -C "$TOP" diff --cached --quiet 2>/dev/null; then
    MSG="wip(agent): checkpoint ${REL}"
    if git -C "$TOP" commit -m "$MSG" >>"$LOG" 2>&1; then
      printf '%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$(basename "$TOP")" "$REL" >>"$LOG" 2>/dev/null || true
    fi
  fi
fi
exit 0
