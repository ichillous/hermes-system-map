#!/usr/bin/env bash
# deny-irreversibles.sh — PreToolUse hard-block for the ONLY actions the Hermes
# autonomy charter forbids (plan.md §0). Fires even under
# --dangerously-skip-permissions. Exit 2 = hard block (reason -> stderr -> model).
# Everything NOT matched here is allowed without prompting. Fail-OPEN on parse
# errors for non-destructive tools, fail-CLOSED only for the explicit patterns.
#
# Contract: PreToolUse passes a JSON event on stdin:
#   { "tool_name": "...", "tool_input": { ... }, "cwd": "..." }
set -uo pipefail

WORKSPACE="${CLAUDE_PROJECT_DIR:-/Users/isiahchillous/dev/hermes}"
BLOCKLOG="$WORKSPACE/.agent/blocked.log"
mkdir -p "$WORKSPACE/.agent" 2>/dev/null || true

INPUT="$(cat 2>/dev/null || true)"

# --- extract fields without requiring jq (python3 is always present on macOS) ---
# Use \x1f (unit separator, non-whitespace) so empty middle fields are preserved
# (IFS-whitespace delimiters collapse consecutive separators; \x1f does not).
US=$'\x1f'
IFS="$US" read -r TOOL CMD FILE CWD MCPSQL MCPARG <<EOF
$(python3 - "$INPUT" <<'PY' 2>/dev/null
import json, sys
try:
    d = json.loads(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].strip() else {}
except Exception:
    d = {}
ti = d.get("tool_input", {}) or {}
tool = d.get("tool_name", "")
# command for Bash; file_path for Edit/Write/MultiEdit
cmd = ti.get("command", "") or ""
fp  = ti.get("file_path", "") or ti.get("path", "") or ""
cwd = d.get("cwd", "") or ""
# MCP coverage: SQL-ish payload for DB MCP tools, and the whole tool_input
# (JSON) so the deploy gate can resolve a target repo from a project/name field.
sqlv = ti.get("query", "") or ti.get("sql", "") or ti.get("statement", "") or ""
try:
    arg = json.dumps(ti, ensure_ascii=False)
except Exception:
    arg = ""
def one(s): return " ".join(str(s).split())
print(f"{one(tool)}\x1f{one(cmd)}\x1f{one(fp)}\x1f{one(cwd)}\x1f{one(sqlv)}\x1f{one(arg)}")
PY
)
EOF

block() {
  local reason="$1"
  printf '%s\tTOOL=%s\tREASON=%s\tCMD=%q\n' "$(date -u +%FT%TZ)" "$TOOL" "$reason" "$CMD" >> "$BLOCKLOG" 2>/dev/null || true
  echo "BLOCKED by Hermes deny-list (§0 irreversible): $reason" >&2
  echo "If this is a false positive, the action is one of the 5 charter-forbidden classes; choose a reversible alternative or stage it for the operator." >&2
  exit 2
}

# Lowercased command for matching
LC="$(printf '%s' "$CMD" | tr '[:upper:]' '[:lower:]')"

# ============================================================================
# 1. rm -rf / recursive-force deletes targeting outside the current repo worktree
# ============================================================================
if printf '%s' "$LC" | grep -Eq '(^|[;&|[:space:]])rm([[:space:]]|$)'; then
  # Precise per-segment analysis: split the command on ; && || | and newlines,
  # shlex each segment, and inspect operands ONLY of a real `rm` argv0 that
  # carries recursive+force. Avoids cross-segment false positives (an unrelated
  # absolute path elsewhere in a compound command). Unresolvable variable targets
  # ($VAR) fail open by design.
  RM_REASON="$(CMD_ENV="$CMD" python3 - <<'PY' 2>/dev/null
import os, re, shlex
cmd = os.environ.get("CMD_ENV", "")
WS = "/Users/isiahchillous/dev/hermes"
reason = ""
for seg in re.split(r'\|\||&&|[;|\n]', cmd):
    try: toks = shlex.split(seg)
    except Exception: toks = seg.split()
    i = 0
    while i < len(toks) and (toks[i] in ("sudo","env","command","time","nice") or re.match(r'^[A-Za-z_][A-Za-z0-9_]*=', toks[i])):
        i += 1
    if i >= len(toks) or toks[i] not in ("rm","/bin/rm","/usr/bin/rm"):
        continue
    rest = toks[i+1:]
    shortf = "".join(t[1:] for t in rest if re.match(r'^-[a-zA-Z]+$', t))
    longf  = [t for t in rest if t.startswith("--")]
    has_r = ("r" in shortf) or ("--recursive" in longf)
    has_f = ("f" in shortf) or ("--force" in longf)
    if not (has_r and has_f):
        continue
    for op in rest:
        if op.startswith("-"): continue
        if op == "/": reason = "rm -rf targeting / (filesystem root)"
        elif op in ("~","$HOME") or op.startswith("~/") or op.startswith("$HOME/"): reason = "rm -rf targeting ~ / $HOME"
        elif op == ".." or op.startswith("../") or "/.." in op or op.endswith("/.."): reason = "rm -rf with parent-dir (..) traversal"
        elif op.startswith("/") and not (op == WS or op.startswith(WS + "/")): reason = "rm -rf of absolute path outside workspace (%s)" % op
        if reason: break
    if reason: break
if reason: print(reason)
PY
)"
  [ -n "$RM_REASON" ] && block "$RM_REASON"
fi

# ============================================================================
# 2. git push --force / --force-with-lease to a protected branch
#    Per-segment + per-arg analysis so a protected branch name appearing elsewhere
#    in a compound command (e.g. `git reset --soft origin/main && git push -f origin
#    feature`) does NOT false-positive. Only a force-push whose REF targets a protected
#    branch is blocked.
# ============================================================================
if printf '%s' "$LC" | grep -Eq 'git([[:space:]]|$).*push'; then
  PUSH_REASON="$(CMD_ENV="$CMD" python3 - <<'PY' 2>/dev/null
import os, re, shlex
cmd = os.environ.get("CMD_ENV", "")
protected = {"main", "master", "prod", "production"}
reason = ""
for seg in re.split(r'\|\||&&|[;|\n]', cmd):
    try: toks = shlex.split(seg)
    except Exception: toks = seg.split()
    low = [t.lower() for t in toks]
    if "git" not in low or "push" not in low:
        continue
    forced = any(t in ("--force", "--force-with-lease", "-f") for t in toks) \
        or any(re.match(r'^-[a-zA-Z]*f[a-zA-Z]*$', t) for t in toks)
    if not forced:
        continue
    for t in toks:
        tl = t.lower()
        if tl in protected:
            reason = "force-push to protected branch (%s)" % tl
        else:
            m = re.search(r'(?:^|[:/+])(main|master|prod|production)$', tl)
            if m and not tl.startswith("origin/") and "/" not in tl.split(":")[-1].replace("refs/heads/", ""):
                reason = "force-push to protected branch (%s)" % m.group(1)
        if reason:
            break
    if reason:
        break
if reason:
    print(reason)
PY
)"
  [ -n "$PUSH_REASON" ] && block "$PUSH_REASON"
fi

# ============================================================================
# 3. Destructive production SQL
#    (DROP TABLE/DATABASE, TRUNCATE, DELETE/UPDATE without WHERE, DROP COLUMN)
#    Conservative: block when issued via psql/supabase/db pipelines.
# ============================================================================
if printf '%s' "$LC" | grep -Eq '(psql|supabase[[:space:]]+db|pg_dump|prisma[[:space:]]+db[[:space:]]+execute|drizzle.*push|mysql[[:space:]])'; then
  printf '%s' "$LC" | grep -Eq 'drop[[:space:]]+(table|database|schema)' \
    && block "DROP TABLE/DATABASE/SCHEMA via a DB client (potential prod data loss)"
  printf '%s' "$LC" | grep -Eq 'truncate[[:space:]]' \
    && block "TRUNCATE via a DB client (potential prod data loss)"
  printf '%s' "$LC" | grep -Eq 'alter[[:space:]]+table[[:space:]].*drop[[:space:]]+column' \
    && block "ALTER TABLE ... DROP COLUMN (irreversible schema change on prod)"
  # DELETE/UPDATE without WHERE
  if printf '%s' "$LC" | grep -Eq '(delete[[:space:]]+from|update[[:space:]])' && ! printf '%s' "$LC" | grep -Eq 'where'; then
    block "DELETE/UPDATE without a WHERE clause via a DB client"
  fi
fi

# ============================================================================
# 4. Deleting/overwriting secrets, .env*, or memory stores
# ============================================================================
# rm / mv / truncating-redirect targeting protected paths
if printf '%s' "$LC" | grep -Eq '(\brm\b|\bmv\b|\btruncate\b|>[[:space:]]*[^>])'; then
  if printf '%s' "$CMD" | grep -Eq '(^|[[:space:]/])\.env([.[:space:]/"'\'']|$)' \
     || printf '%s' "$CMD" | grep -Eq '\.harness-mem(/|[[:space:]"'\'']|$)' \
     || printf '%s' "$CMD" | grep -Eq '\.remember(/|[[:space:]"'\'']|$)'; then
    # allow APPENDS (>>) and reads; block rm/mv/overwrite(>)
    if printf '%s' "$LC" | grep -Eq '\brm\b|\bmv\b|\btruncate\b' \
       || printf '%s' "$CMD" | grep -Eq '[^>]>[[:space:]]*[^>[:space:]].*(\.env|\.harness-mem|\.remember)'; then
      block "delete/overwrite of secrets, .env*, .harness-mem/, or .remember/ (charter-protected)"
    fi
  fi
fi
# Edit/Write/MultiEdit overwriting protected files
case "$TOOL" in
  Edit|Write|MultiEdit|NotebookEdit)
    if printf '%s' "$FILE" | grep -Eq '(^|/)\.env([.0-9A-Za-z_-]*)?$|/\.harness-mem/|/\.remember/'; then
      block "Write/Edit targeting a charter-protected file (.env*/.harness-mem/.remember)"
    fi
    ;;
esac

# ============================================================================
# 5. Prod deploy/publish unless advisory verifier verdict == PASS
# ============================================================================
deploy_match=""
printf '%s' "$LC" | grep -Eq 'vercel([[:space:]].*)?--prod'                 && deploy_match="vercel --prod"
printf '%s' "$LC" | grep -Eq 'wrangler[[:space:]]+(deploy|publish)'         && deploy_match="wrangler deploy"
printf '%s' "$LC" | grep -Eq 'amplify[[:space:]]+push'                      && deploy_match="amplify push"
printf '%s' "$LC" | grep -Eq '(^|[[:space:]&|;])npm[[:space:]]+publish'     && deploy_match="npm publish"
if [ -n "$deploy_match" ]; then
  # Resolve the repo being deployed from cwd's git toplevel; fall back to any
  # workspace repo dir-name appearing in the command. Then require THAT repo's
  # verdict to be exactly PASS (a PARTIAL pulse never satisfies the gate).
  REPO=""
  if [ -n "${CWD:-}" ]; then
    REPO="$(basename "$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null || true)" 2>/dev/null || true)"
  fi
  if [ -z "$REPO" ] || [ "$REPO" = "." ]; then
    for r in husnafe forge614-next J-and-F-Auto-Columbus nextjs-with-supabase hermes-system-map; do
      printf '%s' "$CMD" | grep -q "$r" && REPO="$r"
    done
  fi
  VF="$WORKSPACE/.agent/verifier-${REPO}.json"
  if [ -z "$REPO" ]; then
    block "prod deploy/publish ($deploy_match) — cannot resolve target repo to check its verifier verdict"
  elif ! python3 -c "import json,sys;d=json.load(open(sys.argv[1]));sys.exit(0 if str(d.get('verdict','')).upper()=='PASS' else 1)" "$VF" 2>/dev/null; then
    block "prod deploy/publish ($deploy_match) for '$REPO' without an exact PASS verdict in .agent/verifier-${REPO}.json (run: verify.sh $REPO --full)"
  fi
fi

# ============================================================================
# 6. MCP tool-call coverage (PreToolUse matcher mcp__.*)
#    Classes 1-5 above watch Bash/Edit/Write only, so MCP DB + deploy tools
#    bypass them. Gate by tool-name NAMESPACE (catches ambient MCP tools that
#    aren't in .mcp.json). Non-DB / non-deploy MCP tools fall through (allowed).
# ============================================================================
case "$TOOL" in
  mcp__*)
    LCT="$(printf '%s' "$TOOL" | tr '[:upper:]' '[:lower:]')"

    # 6a. Class-3 via a DB MCP server: destructive SQL in tool_input.query/sql/statement.
    if printf '%s' "$LCT" | grep -Eq 'supabase|postgres|prisma|neon|(^|_)d1(_|$)|database|mysql'; then
      LCQ="$(printf '%s' "$MCPSQL" | tr '[:upper:]' '[:lower:]')"
      printf '%s' "$LCQ" | grep -Eq 'drop[[:space:]]+(table|database|schema)' \
        && block "DROP TABLE/DATABASE/SCHEMA via MCP DB tool ($TOOL) — potential prod data loss"
      printf '%s' "$LCQ" | grep -Eq 'truncate[[:space:]]' \
        && block "TRUNCATE via MCP DB tool ($TOOL) — potential prod data loss"
      printf '%s' "$LCQ" | grep -Eq 'alter[[:space:]]+table[[:space:]].*drop[[:space:]]+column' \
        && block "ALTER TABLE ... DROP COLUMN via MCP DB tool ($TOOL) — irreversible schema change"
      if printf '%s' "$LCQ" | grep -Eq '(delete[[:space:]]+from|update[[:space:]])' && ! printf '%s' "$LCQ" | grep -Eq 'where'; then
        block "DELETE/UPDATE without a WHERE clause via MCP DB tool ($TOOL)"
      fi
    fi

    # 6b. Class-5 via a deploy MCP tool: a prod deploy requires a PASS verdict.
    #     Gate only when the tool's ACTION segment (after the last __) is an actual
    #     deploy verb on a deploy provider — so read-only tools (list_deployments,
    #     get_deployment, list_projects) whose action starts with list/get pass.
    ACT="${LCT##*__}"
    is_deploy=0
    if printf '%s' "$ACT" | grep -Eq '^(deploy|publish)' && printf '%s' "$LCT" | grep -Eq 'vercel|cloudflare|amplify|workers|netlify|wrangler|pages'; then is_deploy=1; fi
    printf '%s' "$LCT" | grep -Eq 'deploy_to_vercel' && is_deploy=1
    printf '%s' "$ACT" | grep -Eq '^push$' && printf '%s' "$LCT" | grep -Eq 'amplify' && is_deploy=1
    if [ "$is_deploy" = 1 ]; then
      # Resolve target repo from the tool_input (project/name/path), else fail closed.
      MREPO=""
      for r in husnafe forge614-next J-and-F-Auto-Columbus nextjs-with-supabase hermes-system-map; do
        printf '%s' "$MCPARG" | grep -q "$r" && MREPO="$r"
      done
      if [ -z "$MREPO" ] && [ -n "${CWD:-}" ]; then
        MREPO="$(basename "$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null || true)" 2>/dev/null || true)"
      fi
      MVF="$WORKSPACE/.agent/verifier-${MREPO}.json"
      if [ -z "$MREPO" ] || [ "$MREPO" = "." ]; then
        block "prod deploy via MCP tool ($TOOL) — cannot resolve target repo to check its verifier verdict (stage it deliberately)"
      elif ! python3 -c "import json,sys;d=json.load(open(sys.argv[1]));sys.exit(0 if str(d.get('verdict','')).upper()=='PASS' else 1)" "$MVF" 2>/dev/null; then
        block "prod deploy via MCP tool ($TOOL) for '$MREPO' without an exact PASS verdict in .agent/verifier-${MREPO}.json (run: verify.sh $MREPO --full)"
      fi
    fi
    ;;
esac

exit 0
