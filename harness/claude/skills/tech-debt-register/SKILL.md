---
name: tech-debt-register
description: >-
  Use when the user asks to inventory, audit, quantify, or track technical debt
  in a Hermes repo — phrases like "tech debt register", "technical debt audit",
  "what's our debt", "catalog the TODOs/FIXMEs", "what shortcuts are in prod",
  "score our debt by severity and effort", or "remediation backlog". Produces a
  quantified, evidence-linked register (severity x effort), a scorecard, and a
  "workarounds live in prod" section. Sources debt from failing/skipped tests,
  audit findings, TODO/FIXME/HACK greps, and known anti-patterns. Output goes to
  docs/tech-debt/register.md inside the target repo.
---

# Tech-Debt Register

Author an honest, quantified technical-debt register for a single repo. Every
item is linked to **evidence** (a `path:line`, a test name, a grep hit, an audit
finding) so it cannot be hand-waved. Severity and effort are scored so the team
can sort the remediation backlog by leverage, not by who shouted loudest.

## When to use

- A repo "feels" unmaintainable and you need a concrete, prioritized list.
- Before a refactor, migration, or audit hand-off, to baseline what's owed.
- After incidents, to record the shortcuts and workarounds shipped under pressure.
- Quarterly debt review / planning input.

Do **not** use this to write aspirational roadmaps. The register records debt
that *already exists*, with proof. Aspirations without evidence get cut.

## Workspace repos (pick one per register)

| Repo | Stack | Where debt usually hides |
| --- | --- | --- |
| `husnafe` | Supabase + Vite | RLS gaps, client-side secrets, untyped Supabase queries, Vite env leaks |
| `forge614-next` | Drizzle + Next + Cloudflare | Drizzle migrations drift, edge-runtime incompat, `wrangler` config, server/client boundary |
| `J-and-F-Auto-Columbus` | Next + Amplify + Cognito | Cognito auth flows, Amplify SSR env vars, `amplify.yml`, RESET_REQUIRED users |
| `nextjs-with-supabase` | Supabase SSR | cookie/session handling, middleware auth, service-role key misuse |

Run the register against **one** repo at a time. The output lives in that repo:
`docs/tech-debt/register.md`.

## Method

### 1. Gather evidence (do not skip — evidence is the whole point)

Run the grep recipe from `scripts/scan-debt.sh` against the target repo. It
collects TODO/FIXME/HACK/XXX/`@ts-ignore`/`eslint-disable`/`as any` and a few
stack-specific smells.

```bash
bash .claude/skills/tech-debt-register/scripts/scan-debt.sh <repo-path>
```

Then collect the other three evidence sources:

- **Failing / skipped tests.** Run the repo's test command and capture
  failures plus `.skip` / `.todo` / `it.only` / `xit` markers. A skipped test is
  almost always documenting a known gap.
  - `husnafe`, `nextjs-with-supabase`: `npm test` / `vitest`
  - `forge614-next`: `npm test` (check for `drizzle` migration tests)
  - `J-and-F-Auto-Columbus`: `npm test`; also `next build` — build warnings are debt.
- **Audit findings.** `npm audit`, `tsc --noEmit`, `next lint` / `eslint .`,
  and any existing security/lighthouse reports under `docs/`.
- **Known anti-patterns.** Stack-specific (see table above). Inspect, don't guess —
  open the file and cite the line.

### 2. Turn each finding into a register row

Copy `templates/tech-debt-register.md` to `docs/tech-debt/register.md` in the
target repo and fill the table. One row per discrete debt item. Columns:

| Column | Rule |
| --- | --- |
| ID | `TD-001`, `TD-002`, … stable, never reused |
| Area | subsystem: `auth`, `db`, `build`, `ci`, `ui`, `api`, `infra`, `tests` |
| Description | one sentence, specific. No "improve error handling" — say which call. |
| Severity (1-5) | see rubric below |
| Effort (S/M/L) | S < 0.5 day, M 0.5-2 days, L > 2 days |
| Risk if ignored | the concrete bad outcome (data leak, outage, silent corruption) |
| Evidence | `src/foo.ts:42`, a test name, or a grep/audit line. **Required.** |
| Remediation | the actual fix, not "refactor" |
| Owner | a name or `unassigned` |
| Status | `open` / `in-progress` / `accepted` (won't fix, justified) / `done` |

### 3. Score severity x effort

**Severity (impact if it bites):**

| S | Meaning |
| --- | --- |
| 5 | Security/data-loss/auth bypass; or actively breaking prod. |
| 4 | Will cause an outage or corruption under foreseeable load/input. |
| 3 | Correctness bug behind a flag, or major maintainability tax. |
| 2 | Annoyance, flaky test, slow path, localized smell. |
| 1 | Cosmetic / style / nice-to-have. |

**Priority = high Severity x low Effort first.** Surface the top quick wins
(Sev >= 4, Effort S/M) explicitly in the scorecard. A Sev-5/Effort-S item is a
"fix this week" item; a Sev-2/Effort-L item is "accept or defer".

### 4. Fill the scorecard and "workarounds live in prod"

- **Scorecard**: counts by severity, by area, by status; total estimated effort;
  the named top-5 by priority. Gives a one-glance health read.
- **Workarounds live in prod**: the dangerous subset — shortcuts, hardcoded
  values, disabled safety checks, `// temporary` hacks, commented-out validation
  that are *currently running in production*. These get extra scrutiny because
  they are silent. Each links to evidence and states the blast radius.

### 5. Be honest

- No evidence, no row. If you can't cite it, you're guessing — cut it or go look.
- Don't inflate severity to win attention; the rubric is the contract.
- Record `accepted` debt too (with the justification). A register that hides
  known-and-tolerated debt is lying by omission.

## Output location convention

```
<repo>/docs/tech-debt/register.md
```

One register per repo. Re-run periodically; keep IDs stable, update `Status`,
append new `TD-###` rows rather than renumbering.

## Grep recipe (also in scripts/scan-debt.sh)

```bash
# markers
rg -n --no-heading -i 'TODO|FIXME|HACK|XXX|WORKAROUND|TEMPORARY|@deprecated' \
  --glob '!node_modules' --glob '!*.lock' <repo>
# suppressions (each is debt: a check someone turned off)
rg -n --no-heading '@ts-ignore|@ts-expect-error|eslint-disable|// *prettier-ignore|as any' \
  --glob '!node_modules' <repo>
# skipped/forced tests (documented gaps)
rg -n --no-heading '\.(skip|only|todo)\(|xit\(|xdescribe\(' \
  --glob '!node_modules' <repo>
# stack smells: leaked secrets / service-role in client, any-typed db
rg -n --no-heading 'service_role|SUPABASE_SERVICE|dangerouslySetInnerHTML|process\.env\.[A-Z_]+!' \
  --glob '!node_modules' <repo>
```

If `rg` is unavailable, `scripts/scan-debt.sh` falls back to `grep -rn`.

## Short example

A grep hits `src/lib/supabase.ts:18: // FIXME: using service_role key on client`
in `husnafe`. That becomes:

| ID | Area | Description | Sev | Eff | Risk if ignored | Evidence | Remediation | Owner | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| TD-001 | auth | `service_role` Supabase key bundled into Vite client build | 5 | M | Full DB read/write exposed to any visitor; total RLS bypass | `src/lib/supabase.ts:18`; grep `service_role` | Move privileged calls to an edge function; ship only the anon key client-side | unassigned | open |

That row also belongs in **Workarounds live in prod** (blast radius: entire
database), because it is live and silent.
