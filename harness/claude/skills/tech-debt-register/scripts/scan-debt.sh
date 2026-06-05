#!/usr/bin/env bash
# scan-debt.sh — collect technical-debt evidence from a repo.
# Usage: bash scan-debt.sh <repo-path>
# Prints grouped, line-numbered hits. Prefers ripgrep; falls back to grep -rn.
set -uo pipefail

REPO="${1:-.}"
if [[ ! -d "$REPO" ]]; then
  echo "error: '$REPO' is not a directory" >&2
  echo "usage: bash scan-debt.sh <repo-path>" >&2
  exit 1
fi

EXCLUDES_RG=(--glob '!node_modules' --glob '!*.lock' --glob '!dist' --glob '!.next' --glob '!build' --glob '!.git')
EXCLUDES_GREP=(--exclude-dir=node_modules --exclude-dir=.git --exclude-dir=dist --exclude-dir=.next --exclude-dir=build --exclude='*.lock')

have_rg() { command -v rg >/dev/null 2>&1; }

scan() {
  # $1 = section title, $2 = regex, $3 = "i" for case-insensitive (optional)
  local title="$1" pat="$2" ci="${3:-}"
  echo ""
  echo "=== $title ==="
  if have_rg; then
    # rg skips binary files by default
    if [[ "$ci" == "i" ]]; then
      rg -n --no-heading -i "${EXCLUDES_RG[@]}" "$pat" "$REPO" || echo "(none)"
    else
      rg -n --no-heading "${EXCLUDES_RG[@]}" "$pat" "$REPO" || echo "(none)"
    fi
  else
    local flags=(-rn -E -I)  # -I: skip binary files
    [[ "$ci" == "i" ]] && flags+=(-i)
    grep "${flags[@]}" "${EXCLUDES_GREP[@]}" "$pat" "$REPO" || echo "(none)"
  fi
}

echo "Tech-debt scan: $REPO"
echo "Tool: $(have_rg && echo ripgrep || echo 'grep (fallback)')"
echo "Date: $(date +%Y-%m-%d)"

scan "Markers (TODO/FIXME/HACK/XXX/WORKAROUND/TEMP/deprecated)" \
  'TODO|FIXME|HACK|XXX|WORKAROUND|TEMPORARY|TEMP[^L]|@deprecated' i

scan "Suppressions (each is a check someone turned off)" \
  '@ts-ignore|@ts-expect-error|eslint-disable|prettier-ignore|as any'

scan "Skipped/forced tests (documented gaps)" \
  '\.(skip|only|todo)\(|xit\(|xdescribe\('

scan "Stack smells (leaked secrets, non-null env, raw HTML)" \
  'service_role|SUPABASE_SERVICE|AWS_SECRET|dangerouslySetInnerHTML|process\.env\.[A-Z_]+!'

scan "Disabled safety (commented validation / auth, force flags)" \
  '// *(validate|auth|check|guard)|--force|skipAuth|allowAny|bypass'

echo ""
echo "=== Counts ==="
for label in "TODO/FIXME/HACK" "@ts-ignore/as any" "test .skip/.only"; do :; done
if have_rg; then
  printf 'markers:      %s\n' "$(rg -c -i "${EXCLUDES_RG[@]}" 'TODO|FIXME|HACK|XXX' "$REPO" 2>/dev/null | awk -F: '{s+=$NF} END{print s+0}')"
  printf 'suppressions: %s\n' "$(rg -c "${EXCLUDES_RG[@]}" '@ts-ignore|@ts-expect-error|eslint-disable|as any' "$REPO" 2>/dev/null | awk -F: '{s+=$NF} END{print s+0}')"
  printf 'skipped tests:%s\n' "$(rg -c "${EXCLUDES_RG[@]}" '\.(skip|only|todo)\(|xit\(|xdescribe\(' "$REPO" 2>/dev/null | awk -F: '{s+=$NF} END{print s+0}')"
fi

echo ""
echo "Next: also run the test suite, 'npm audit', 'tsc --noEmit', and lint —"
echo "failing/skipped tests and audit findings are debt rows too. See SKILL.md step 1."
