#!/usr/bin/env bash
# install.sh — install this canonical Claude Code harness into a workspace.
#
#   bash install.sh <workspace-root> [--copy]
#
# Default mode symlinks harness/claude/* into <workspace>/.claude/* so edits to the
# canonical copy propagate. --copy makes independent copies instead. It also drops
# mcp.json -> <workspace>/.mcp.json (only if absent) and verifies the deny-list battery.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$HERE/claude"
WS="${1:-}"
MODE="symlink"
[ "${2:-}" = "--copy" ] && MODE="copy"

if [ -z "$WS" ]; then
  echo "usage: bash install.sh <workspace-root> [--copy]" >&2
  exit 2
fi
WS="$(cd "$WS" 2>/dev/null && pwd || { echo "no such dir: $1" >&2; exit 2; })"
DST="$WS/.claude"
mkdir -p "$DST"

link_or_copy() { # $1 = relative path under claude/
  local rel="$1" s="$SRC/$1" d="$DST/$1"
  mkdir -p "$(dirname "$d")"
  if [ "$MODE" = "symlink" ]; then
    ln -sfn "$s" "$d"
  else
    rm -rf "$d"; cp -R "$s" "$d"
  fi
  echo "  $MODE  .claude/$rel"
}

echo "Installing harness ($MODE) into $WS"
link_or_copy settings.json
link_or_copy hooks
link_or_copy agents
link_or_copy skills

# MCP config: never clobber an existing one.
if [ ! -e "$WS/.mcp.json" ]; then
  cp "$HERE/mcp.json" "$WS/.mcp.json"; echo "  copy   .mcp.json"
else
  echo "  skip   .mcp.json (already present)"
fi

echo "Verifying deny-list battery…"
python3 "$DST/hooks/_run_tests.py" | tail -1

cat <<EOF

Done. Next:
  - Review $WS/.claude/settings.json (hooks use \$CLAUDE_PROJECT_DIR — no path edits needed).
  - The charter lives at harness/plan.md; copy or reference it as your workspace CLAUDE.md context.
  - Auto-commit is on by default; disable with HERMES_AUTOCOMMIT=0.
EOF
