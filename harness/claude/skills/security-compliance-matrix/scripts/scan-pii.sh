#!/usr/bin/env bash
# scan-pii.sh — grep a repo for candidate PII/PCI fields to seed the data matrix.
# Over-reports on purpose; curate the output by hand.
# Usage: scripts/scan-pii.sh <repo-path>
set -euo pipefail

REPO="${1:?usage: scan-pii.sh <repo-path>}"
[ -d "$REPO" ] || { echo "not a directory: $REPO" >&2; exit 1; }

# Field/column names that usually carry personal, financial, or sensitive data.
PATTERN='email|phone|first[_-]?name|last[_-]?name|full[_-]?name|address|street|postal|zip[_-]?code|dob|date[_-]?of[_-]?birth|ssn|tax[_-]?id|passport|drivers?[_-]?license|cardholder|\bpan\b|cvc|cvv|iban|account[_-]?number|routing[_-]?number|stripe[_-]?customer|payment[_-]?intent|\bpassword\b|api[_-]?key|ip[_-]?address|latitude|longitude'

# Where schemas / types live across the Hermes repos.
# Schemas/types live in .sql/.ts/.prisma; .tsx view files are mostly noise.
# Pass --tsx as a 2nd arg to also scan components.
INCLUDE=(--include='*.sql' --include='*.ts' --include='*.prisma')
[ "${2:-}" = "--tsx" ] && INCLUDE+=(--include='*.tsx')
EXCLUDE=(--exclude-dir=node_modules --exclude-dir=.next --exclude-dir=.git --exclude-dir=dist --exclude-dir=build --exclude-dir=.open-next)

echo "== Candidate PII/PCI fields in: $REPO =="
echo "(curate by hand — false positives expected)"
echo

grep -rniE "${INCLUDE[@]}" "${EXCLUDE[@]}" "$PATTERN" "$REPO" 2>/dev/null \
  | grep -viE 'import |from "|from '\''|//|/\*|\* ' \
  | sed "s#${REPO%/}/##" \
  | sort -u \
  || echo "(no matches — confirm the path and file types)"

echo
echo "Next: classify each as PII / PCI / sensitive / public in docs/security/pii-matrix.md"
