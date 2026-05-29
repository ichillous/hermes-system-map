# Debugging Workflow — Multi-Phase Root Cause Analysis

From the `systematic-debugging` skill — a structured 4-phase approach.

## Phase 1: Understand the Bug

**Before making any changes, answer:**
1. What is the expected behavior?
2. What is the actual behavior?
3. What's the error message or symptom?
4. When does it happen? (always / intermittently / specific conditions)

**Tools:** `read_file` (logs, error output), `terminal` (reproduce), `search_files` (find related code)

## Phase 2: Find the Root Cause

**Systematic narrowing:**
1. Check the obvious first: missing imports, type errors, env vars
2. Binary search on the codebase: comment out sections until error disappears
3. Check recent commits: `git log --oneline -5`, `git diff HEAD~1`
4. Check for corrupted source files (automated agents leave line-number prefixes)
5. Check node_modules for version compatibility

**Tools:** `terminal` (git), `read_file` (stack trace), `search_files` (pattern grep), `execute_code` (binary search automation)

## Phase 3: Fix the Bug

1. Smallest possible change that fixes the root cause
2. Don't fix symptoms, don't refactor unrelated code
3. Verify with type-checker (`npx tsc --noEmit`)
4. Verify with build (`npm run build`)

**Tools:** `patch` (targeted edits), `terminal` (verify)

## Phase 4: Prevent Regression

1. If applicable, suggest a test
2. Document the fix in skill/memory if it's a recurring pattern
3. `skill_manage(action='patch')` if skill was found outdated during debugging

## Common Failure Patterns

| Symptom | Likely Cause | Fix |
|---------|-------------|-----|
| EACCES on .config | HOME dir permissions | Set HOME=/tmp/... |
| "Unterminated regexp literal" in Turbopack | Extra/missing JSX tag or unmatched paren | Check tag structure |
| Module not found: @/lib/db | Path alias not resolved | Check tsconfig paths |
| body is type 'unknown' | TypeScript strict mode on Response | Add type assertion |
| npm ERR EACCES | npm cache permissions | Set HOME or npm cache dir |
| "Cannot find module 'gel'" | Drizzle ORM peer deps missing | Install gel or skipLibCheck |
