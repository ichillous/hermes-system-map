#!/usr/bin/env bash
# dep-audit.sh — run npm audit + a light secret/lockfile sniff for the threat-model notes.
# Usage: scripts/dep-audit.sh <repo-path>
set -uo pipefail

REPO="${1:?usage: dep-audit.sh <repo-path>}"
[ -d "$REPO" ] || { echo "not a directory: $REPO" >&2; exit 1; }
[ -f "$REPO/package.json" ] || { echo "no package.json in $REPO" >&2; exit 1; }

echo "== Dependency audit: $REPO =="

# Lockfile presence
for lf in package-lock.json pnpm-lock.yaml yarn.lock bun.lockb; do
  [ -f "$REPO/$lf" ] && echo "lockfile: $lf present"
done
[ -f "$REPO/package-lock.json" ] || [ -f "$REPO/pnpm-lock.yaml" ] || [ -f "$REPO/yarn.lock" ] || [ -f "$REPO/bun.lockb" ] \
  || echo "WARNING: no lockfile found — audit results may be unreliable"

echo
echo "-- npm audit summary --"
# --omit=dev focuses on shipped deps; drop it to include dev/build chain.
AUDIT_JSON="$(cd "$REPO" && npm audit --json 2>/dev/null)"
if command -v jq >/dev/null 2>&1 && [ -n "$AUDIT_JSON" ]; then
  echo "$AUDIT_JSON" | jq -r '
    .metadata.vulnerabilities as $v
    | "critical: \($v.critical)  high: \($v.high)  moderate: \($v.moderate)  low: \($v.low)  total: \($v.total)"
  ' 2>/dev/null || echo "(could not parse audit json — run \`npm audit\` directly)"
  echo
  echo "-- high/critical advisories --"
  echo "$AUDIT_JSON" | jq -r '
    .vulnerabilities // {} | to_entries[]
    | select(.value.severity=="high" or .value.severity=="critical")
    | "\(.value.severity)\t\(.key)\t\(.value.range // "?")\t\(.value.fixAvailable // "?" | tostring)"
  ' 2>/dev/null || echo "(none parsed)"
else
  echo "(jq not available or empty output — run \`npm audit\` in $REPO manually)"
fi

echo
echo "-- secret / env sniff --"
git -C "$REPO" ls-files 2>/dev/null | grep -E '(^|/)\.env($|\.)' | grep -vE '\.env\.(example|sample|template)$' \
  && echo "WARNING: committed .env files above" || echo "no committed .env files (good)"

echo
echo "Record high/critical rows in docs/security/threat-model.md under Dependency audit notes."
