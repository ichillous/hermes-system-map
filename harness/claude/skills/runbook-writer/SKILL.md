---
name: runbook-writer
description: >-
  Use when authoring operational runbooks for the Hermes repos — CI/CD build/test/deploy
  procedures or incident-response playbooks. Triggers: "write a runbook", "deploy runbook",
  "rollback procedure", "on-call playbook", "incident response doc", "what do we do when the
  build breaks", "how do we deploy forge614 / husnafe / J&F / nextjs-with-supabase", "escalation
  steps", "postmortem template", or any request to document a repeatable operational procedure.
  Produces docs-as-code runbooks under docs/runbooks/ with copy-pasteable commands current to
  each target (Vercel, Cloudflare/OpenNext, AWS Amplify, Supabase).
---

# Runbook Writer

Authors operational runbooks for the Hermes workspace. A runbook is a single, self-contained
document that an on-call engineer can follow top-to-bottom under pressure without guessing.

## When to use

- Documenting how to build, test, and deploy a specific app to a specific target.
- Writing a rollback procedure for a deploy target.
- Writing an incident-response playbook (alert -> triage -> diagnose -> mitigate -> verify -> postmortem).
- Standing up an on-call rotation doc with escalation paths and a common-alerts table.

## Principles (docs-as-code)

1. **One runbook per operational concern.** Don't merge "deploy forge614" and "Supabase outage"
   into one file. Each runbook answers exactly one operational question.
2. **Copy-pasteable, current commands.** Every command block must run as-is from the repo root.
   Pull the real script names from each repo's `package.json` (see the matrix below) — never invent
   `npm run deploy` if the repo doesn't define it.
3. **Always include rollback.** A CI/CD runbook without a tested rollback is incomplete. Every
   deploy target section ends with an explicit ROLLBACK procedure.
4. **Name the human.** Incident runbooks name the on-call owner, the escalation chain, and where
   alerts fire. Placeholders (`@owner`, `#channel`) are fine but must be present, not omitted.
5. **Date and version it.** Put `Last verified: YYYY-MM-DD` at the top so staleness is visible.

## Output location

Write runbooks to:

```
docs/runbooks/<concern>.md
```

Examples:
- `docs/runbooks/deploy-forge614-cloudflare.md`
- `docs/runbooks/deploy-jandf-amplify.md`
- `docs/runbooks/deploy-nextjs-supabase-vercel.md`
- `docs/runbooks/incident-supabase-outage.md`
- `docs/runbooks/incident-deploy-failure.md`

Place the file in the repo it concerns (e.g. `forge614-next/docs/runbooks/...`) when the runbook is
repo-specific; use the workspace-root `docs/runbooks/` only for cross-repo concerns.

## Method

1. **Pick the template.** CI/CD -> `templates/cicd-runbook.md`. Incident -> `templates/incident-runbook.md`.
2. **Identify the target** from the per-repo matrix below and copy only the relevant target section.
3. **Fill every command** from the repo's real `package.json` scripts and deploy config. Verify
   script names exist before pasting them.
4. **Write the rollback** (CI/CD) or the full triage->postmortem loop (incident). Do not stop early.
5. **Add the metadata header** (owner, last-verified date, related runbooks) and save under `docs/runbooks/`.

## Repo -> target matrix (verified 2026-06-04)

| Repo | Stack | Deploy target | Build command | Deploy command | Rollback hook |
|------|-------|---------------|---------------|----------------|---------------|
| `forge614-next` | Drizzle + Next + Cloudflare | Cloudflare Workers via OpenNext | `npm run build:worker` (`opennextjs-cloudflare build`) | `npm run deploy` (`opennextjs-cloudflare build && opennextjs-cloudflare deploy`) | `wrangler rollback` / redeploy prior version |
| `J-and-F-Auto-Columbus` | Next + Amplify + Cognito | AWS Amplify Hosting (SSR) | `npm run build` (driven by `amplify.yml`) | Amplify Console git push / "Redeploy this version" | Amplify Console -> redeploy prior successful build |
| `nextjs-with-supabase` | Next + Supabase SSR | Vercel | `npm run build` | `vercel --prod` / git push to main | Vercel dashboard -> "Promote to Production" on prior deploy |
| `husnafe` | Supabase + Vite (SPA) | static host (Vite `dist/`) + Supabase backend | `npm run build` (`tsc -b && vite build`) | upload `dist/` to host; `supabase db push` for migrations | redeploy prior `dist/`; `supabase migration repair` / down migration |

Notes that must make it into the relevant runbooks:
- **forge614-next**: Cloudflare Queues binding is removed from `wrangler.jsonc` (requires Workers Paid).
  KV (`RATE_LIMITER`) and R2 (`FORGE_R2`) bindings are live. Run `npm run cf-typegen` after binding changes.
  Drizzle migrations: `npm run db:migrate` (apply), `npm run db:generate` (author), `npm run db:check`.
- **J-and-F-Auto-Columbus**: Amplify SSR compute does NOT inherit Console env vars at request time.
  `amplify.yml` bakes `AWS_REGION|COGNITO_|JFAUTO_|ADMIN_ALLOWED_EMAIL|NEXT_PUBLIC_` into
  `.env.production` during build. Any new server-read env var must be added to that grep allowlist or
  it will be undefined in production. No Vercel, no Supabase here — AWS-native only.
- **nextjs-with-supabase**: SSR auth via `@supabase/ssr` cookies; env vars set in Vercel project
  settings. Migrations live under `supabase/`.
- **husnafe**: SPA build (`tsc -b && vite build`); DB types regen via `npm run gen:db-types`
  (`supabase gen types ... --linked`). Tests: `npm run test` (vitest), RLS via dedicated config.

## Example

Request: "Write the deploy runbook for forge614."

1. CI/CD template -> Cloudflare/OpenNext target section.
2. Build: `npm run build:worker`; deploy: `npm run deploy`; preview: `npm run preview`.
3. Rollback: `wrangler deployments list` then `wrangler rollback [<version-id>]`.
4. Save to `forge614-next/docs/runbooks/deploy-forge614-cloudflare.md` with owner + last-verified header.

## Files

- `templates/cicd-runbook.md` — build/test/deploy + per-target ROLLBACK (Vercel, Cloudflare/OpenNext, AWS Amplify, Supabase/Vite).
- `templates/incident-runbook.md` — alert -> triage -> diagnose -> mitigate -> verify -> postmortem, with on-call, escalation, and a common-alerts table.
