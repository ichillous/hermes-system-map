#!/usr/bin/env bash
# list-routes.sh — scan a Hermes repo and print candidate OpenAPI paths.
# Use the output as a checklist: every live route must appear in docs/api/openapi.yaml.
#
# Usage: ./list-routes.sh <repo-path>
#   e.g. ./list-routes.sh ~/dev/hermes/forge614-next
set -euo pipefail

REPO="${1:-.}"
if [[ ! -d "$REPO" ]]; then
  echo "error: repo path not found: $REPO" >&2
  exit 1
fi

echo "# Candidate API surface for: $REPO"
echo

# --- Next.js App Router routes: app/api/**/route.{ts,js} -----------------------
# Directory path becomes the URL path; [id] -> {id}. Methods read from exports.
echo "## Next.js app/api routes"
found_next=0
while IFS= read -r route; do
  found_next=1
  dir="$(dirname "$route")"
  # strip everything up to and including /app/api -> /api/...
  url="/api/${dir#*app/api/}"
  [[ "$dir" == */app/api ]] && url="/api"
  url="$(printf '%s' "$url" | tr '[]' '{}')"   # [id] -> {id}
  methods="$(grep -Eo 'export (async )?function (GET|POST|PUT|PATCH|DELETE|HEAD|OPTIONS)' "$route" 2>/dev/null \
            | grep -Eo '(GET|POST|PUT|PATCH|DELETE|HEAD|OPTIONS)' | sort -u | paste -sd, -)"
  printf '  %-45s %s\n' "$url" "[${methods:-?}]"
done < <(find "$REPO" -type f \( -name 'route.ts' -o -name 'route.js' \) -path '*app/api/*' 2>/dev/null | grep -v node_modules | sort)
[[ "$found_next" -eq 0 ]] && echo "  (none)"
echo

# --- Supabase edge functions: supabase/functions/<name>/index.ts ---------------
echo "## Supabase edge functions  ->  /functions/v1/<name>"
found_fn=0
while IFS= read -r fn; do
  found_fn=1
  name="$(basename "$(dirname "$fn")")"
  [[ "$name" == _* ]] && continue   # skip _shared etc.
  printf '  %-45s %s\n' "/functions/v1/$name" "[POST]"
done < <(find "$REPO" -type f -path '*supabase/functions/*' \( -name 'index.ts' -o -name 'index.js' \) 2>/dev/null | grep -v node_modules | sort)
[[ "$found_fn" -eq 0 ]] && echo "  (none)"
echo

echo "## Next steps"
echo "  - Add any path above that is missing from docs/api/openapi.yaml."
echo "  - Define request/response schemas under components/schemas, then \$ref them."
echo "  - Lint: npx @redocly/cli lint docs/api/openapi.yaml"
