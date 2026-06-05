# Technical-Debt Register — <REPO_NAME>

> Stack: <Supabase+Vite | Drizzle+Next+Cloudflare | Next+Amplify+Cognito | Supabase SSR>
> Last reviewed: <YYYY-MM-DD> by <author>
> Method: `.claude/skills/tech-debt-register` — every row links to evidence.

## Scorecard

| Metric | Value |
| --- | --- |
| Total open items | <n> |
| Severity 5 (critical) | <n> |
| Severity 4 | <n> |
| Severity 3 | <n> |
| Severity 1-2 | <n> |
| Accepted (won't-fix, justified) | <n> |
| Estimated remaining effort | <x S / y M / z L> |

**By area**

| Area | Open | Notes |
| --- | --- | --- |
| auth | <n> | |
| db | <n> | |
| api | <n> | |
| build/ci | <n> | |
| ui | <n> | |
| infra | <n> | |
| tests | <n> | |

**Top 5 by priority (high severity x low effort first)**

1. TD-### — <one-line> — Sev <s> / Eff <e>
2. TD-### — <one-line> — Sev <s> / Eff <e>
3. TD-### — <one-line> — Sev <s> / Eff <e>
4. TD-### — <one-line> — Sev <s> / Eff <e>
5. TD-### — <one-line> — Sev <s> / Eff <e>

## Register

Severity: 5 security/data-loss/auth-bypass or breaking prod · 4 outage/corruption
under foreseeable conditions · 3 correctness-behind-flag or major maintainability
tax · 2 localized smell/flaky · 1 cosmetic.
Effort: S < 0.5d · M 0.5-2d · L > 2d.

| ID | Area | Description | Sev | Eff | Risk if ignored | Evidence (path:line / test) | Remediation | Owner | Status |
| --- | --- | --- | :-: | :-: | --- | --- | --- | --- | --- |
| TD-001 | <area> | <specific one-sentence description> | <1-5> | <S/M/L> | <concrete bad outcome> | `<src/file.ts:NN>` | <actual fix> | <name/unassigned> | open |
| TD-002 | | | | | | | | | open |
| TD-003 | | | | | | | | | open |

## Workarounds live in prod

The dangerous subset: shortcuts, hardcoded values, disabled safety checks, and
"temporary" hacks **currently running in production**. These are silent until
they bite. Each must link to evidence and state its blast radius.

| ID | What was shorted | Why it shipped | Blast radius | Evidence | Trigger to remove |
| --- | --- | --- | --- | --- | --- |
| TD-### | <e.g. validation commented out> | <deadline / incident> | <who/what is exposed> | `<file:line>` | <condition that forces the real fix> |

## Accepted debt (won't fix — justified)

| ID | Item | Why accepted | Re-evaluate when |
| --- | --- | --- | --- |
| TD-### | <item> | <cost/benefit justification> | <date or condition> |

## Evidence appendix

- Grep run: `bash .claude/skills/tech-debt-register/scripts/scan-debt.sh <repo>` on <date> — <hit counts>
- Test run: `<command>` — <n failing, m skipped>
- Audit: `npm audit` (<n vulns>), `tsc --noEmit` (<n errors>), lint (<n warnings>)
