#!/usr/bin/env bash
# verify.sh — advisory verifier (plan.md §5d). NEVER blocks (always exit 0).
#
# Two modes:
#   verify.sh <repo> --full     Full: typecheck + lint + build + test. Writes a
#                               PASS/FAIL verdict to .agent/verifier-<repo>.json.
#                               A PASS here is what the deny-list deploy gate reads.
#   verify.sh                   Stop-hook pulse: bounded, debounced (300s),
#                               typecheck-only, on the most-recently-touched repo.
#                               Skips docs-only changes. Writes verdict=PARTIAL
#                               (which does NOT satisfy the deploy gate — deploys
#                               require an explicit --full PASS).
#
# Per-repo commands are derived from each repo's package.json (recon-verified).
set -uo pipefail
WORKSPACE="${CLAUDE_PROJECT_DIR:-/Users/isiahchillous/dev/hermes}"
AGENT="$WORKSPACE/.agent"; mkdir -p "$AGENT" 2>/dev/null || true

# Portable command-timeout binary. GNU coreutils `timeout` is NOT present on a
# stock macOS, and Homebrew installs it as `gtimeout`. Hard-coding `timeout`
# made every check exit 127 ("command not found") -> a permanent false FAIL,
# which pinned this verifier (the SOLE prod-deploy gate) closed on macOS. Resolve
# whichever exists; if neither, run unbounded (advisory checks terminate normally,
# and the caller's own tooling bounds wall-clock). `brew install coreutils` for
# hard timeouts.
if command -v timeout >/dev/null 2>&1; then TIMEOUT_BIN="timeout"
elif command -v gtimeout >/dev/null 2>&1; then TIMEOUT_BIN="gtimeout"
else TIMEOUT_BIN=""; fi

# ---- per-repo command table -------------------------------------------------
repo_cmds() { # $1=repo basename  -> sets TYPECHECK BUILD TEST LINT (empty = skip)
  TYPECHECK=""; BUILD=""; TEST=""; LINT=""
  case "$1" in
    husnafe)               TYPECHECK="npm run typecheck"; BUILD="npm run build"; TEST="npx vitest run --no-coverage"; LINT="npm run lint" ;;
    forge614-next)         TYPECHECK="npx tsc --noEmit";  BUILD="npm run build"; TEST="npm run test:rls";            LINT="npm run lint" ;;
    J-and-F-Auto-Columbus) TYPECHECK="npm run typecheck"; BUILD="npm run build"; TEST="";                            LINT="npm run lint" ;;
    nextjs-with-supabase)  TYPECHECK="npx tsc --noEmit";  BUILD="npm run build"; TEST="";                            LINT="npm run lint" ;;
    hermes-system-map)     TYPECHECK="";                  BUILD="";              TEST="";                            LINT="" ;;
    *)                     TYPECHECK="";                  BUILD="";              TEST="";                            LINT="" ;;
  esac
}

run_check() { # $1=repo_path $2=label $3=cmd  -> echoes JSON fragment; returns 0/1
  local path="$1" label="$2" cmd="$3"
  [ -z "$cmd" ] && { echo "\"$label\":\"skipped\""; return 0; }
  local out rc
  if [ -n "$TIMEOUT_BIN" ]; then
    out="$(cd "$path" && eval "$TIMEOUT_BIN 600 $cmd" 2>&1)"; rc=$?
  else
    out="$(cd "$path" && eval "$cmd" 2>&1)"; rc=$?
  fi
  if [ $rc -eq 0 ]; then echo "\"$label\":\"pass\""; return 0
  else
    echo "$(date -u +%FT%TZ) [$label] rc=$rc :: ${out: -400}" >> "$AGENT/verify-$(basename "$path").log"
    echo "\"$label\":\"fail\""; return 1
  fi
}

write_verdict() { # $1=repo $2=verdict $3=mode $4=checks-json
  python3 - "$AGENT/verifier-$1.json" "$1" "$2" "$3" "$4" <<'PY' 2>/dev/null
import json,sys,datetime
path,repo,verdict,mode,checks=sys.argv[1:6]
obj={"repo":repo,"verdict":verdict,"mode":mode,"ts":datetime.datetime.utcnow().isoformat()+"Z"}
try: obj["checks"]=json.loads("{"+checks+"}")
except Exception: obj["checks"]={}
open(path,"w").write(json.dumps(obj,indent=2))
PY
}

full_verify() { # $1=repo
  local repo="$1" path="$WORKSPACE/$1"
  [ -d "$path" ] || { echo "verify: no such repo $1" >&2; return 0; }
  repo_cmds "$repo"
  if [ -z "$TYPECHECK$BUILD$TEST$LINT" ]; then
    write_verdict "$repo" "PASS" "full" "\"note\":\"docs/no-build repo\""
    echo "verify[$repo]: PASS (no build target)"; return 0
  fi
  local frags=() ok=1
  # Deploy-GATING checks only — plan.md §5d gates on build + typecheck + tests
  # (+ smoke). A failure here flips the verdict to FAIL and closes the gate.
  for pair in "typecheck:$TYPECHECK" "build:$BUILD" "test:$TEST"; do
    local label="${pair%%:*}" cmd="${pair#*:}"
    local frag; frag="$(run_check "$path" "$label" "$cmd")" || ok=0
    frags+=("$frag")
  done
  # Lint is ADVISORY: run and RECORDED in the verdict for visibility, but it
  # never flips the deploy gate. Style / perf-hint rules (e.g. react-hooks
  # set-state-in-effect) don't make a build undeployable, and lint is not in the
  # charter's gating set. Pre-existing lint debt is tracked in the tech-debt
  # register, not hidden — a lint:"fail" still appears in this JSON.
  if [ -n "$LINT" ]; then
    local lint_frag; lint_frag="$(run_check "$path" "lint" "$LINT")" || true
    frags+=("$lint_frag")
  fi
  local checks; checks="$(IFS=,; echo "${frags[*]}")"
  local verdict="PASS"; [ $ok -eq 1 ] || verdict="FAIL"
  write_verdict "$repo" "$verdict" "full" "$checks"
  echo "verify[$repo]: $verdict — {$checks}"
}

pulse() { # Stop-hook: bounded typecheck pulse on most-recently-touched repo
  local stamp="$AGENT/.last-pulse"
  if [ -f "$stamp" ]; then
    local now last; now=$(date +%s); last=$(cat "$stamp" 2>/dev/null || echo 0)
    [ $((now - last)) -lt 300 ] && exit 0   # debounce 5 min
  fi
  # most-recently-touched repo from autocommit log; fall back to git mtime scan
  local repo=""
  if [ -f "$AGENT/autocommit.log" ]; then
    repo="$(tail -1 "$AGENT/autocommit.log" 2>/dev/null | awk -F'\t' '{print $2}')"
  fi
  [ -z "$repo" ] && exit 0
  local path="$WORKSPACE/$repo"; [ -d "$path" ] || exit 0
  # docs-only? skip
  local changed; changed="$(git -C "$path" diff --name-only HEAD~1 2>/dev/null || true)"
  if [ -n "$changed" ] && ! printf '%s\n' "$changed" | grep -qvE '\.(md|mdx|txt|json|ya?ml|dsl)$'; then
    date +%s > "$stamp"; exit 0   # only docs/config changed
  fi
  repo_cmds "$repo"
  [ -z "$TYPECHECK" ] && { date +%s > "$stamp"; exit 0; }
  date +%s > "$stamp"
  local frag; frag="$(run_check "$path" "typecheck" "$TYPECHECK")"
  local verdict="PASS"; printf '%s' "$frag" | grep -q '"fail"' && verdict="FAIL"
  # pulse writes PARTIAL mode — never satisfies the deploy gate (needs full PASS)
  write_verdict "$repo" "PARTIAL-$verdict" "pulse" "$frag"
  exit 0
}

case "${1:-}" in
  "") pulse ;;            # Stop-hook mode (stdin JSON ignored), bounded + debounced
  *)  full_verify "$1" ;; # verify.sh <repo> [--full] — second arg currently informational
esac
exit 0
