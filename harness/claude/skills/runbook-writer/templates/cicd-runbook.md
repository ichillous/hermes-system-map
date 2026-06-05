# CI/CD Runbook: <App> -> <Target>

> **Owner:** @<owner> · **Backup:** @<backup>
> **Last verified:** <YYYY-MM-DD>
> **Repo:** `<repo-dir>` · **Target:** <Vercel | Cloudflare/OpenNext | AWS Amplify | Supabase/Vite-host>
> **Related runbooks:** [incident-<concern>](./incident-<concern>.md)

This runbook covers building, testing, and deploying **<App>**, plus the **ROLLBACK** procedure.
All commands run from the repo root (`<repo-dir>/`) unless noted. Copy-paste as-is.

---

## 0. Preconditions

- [ ] Logged into the deploy provider CLI (see target section).
- [ ] On the intended branch; working tree clean (`git status`).
- [ ] Required secrets/env vars present (see "Environment" in the target section).
- [ ] `npm ci` has run on a clean checkout (matches lockfile).

---

## 1. Build & Test (all targets)

```bash
npm ci
npm run lint
npm run typecheck   # if defined (forge614 uses `npm run check`; husnafe/J&F define typecheck)
npm test            # if the repo defines tests (husnafe: vitest)
npm run build       # production build
```

A green build + test run is the gate. Do not proceed to deploy on red.

---

## 2. Deploy — choose ONE target section below

<!-- Keep only the section that matches this runbook's target. Delete the rest. -->

---

### Target A — Cloudflare Workers via OpenNext (`forge614-next`)

**CLI auth:** `wrangler login` (or `CLOUDFLARE_API_TOKEN` in env for CI).

**Environment / bindings** (from `wrangler.jsonc`): KV `RATE_LIMITER`, R2 `FORGE_R2`.
Queues are intentionally NOT bound (requires Workers Paid). After changing bindings:

```bash
npm run cf-typegen   # regenerate env.d.ts CloudflareEnv interface
```

**Database migrations (Drizzle)** — run BEFORE deploying app code that depends on them:

```bash
npm run db:generate   # author migration from schema changes
npm run db:check      # verify migration integrity
npm run db:migrate    # apply to the target DB
```

**Deploy:**

```bash
npm run preview       # optional: opennextjs-cloudflare build && preview (local Worker)
npm run deploy        # opennextjs-cloudflare build && opennextjs-cloudflare deploy
```

**Verify:**

```bash
wrangler deployments list
curl -fsS https://<prod-url>/api/health   # or a known route; expect 200
```

#### ROLLBACK — Cloudflare/OpenNext

```bash
wrangler deployments list                 # find the last-known-good version id
wrangler rollback [<version-id>]          # omit id to roll back to previous deployment
```

- If the bad deploy included a **DB migration**, roll the app back first, then reverse the migration
  with a forward "down" migration (Drizzle has no auto-down) authored via `npm run db:generate`.
- Confirm: `wrangler deployments list` shows the good version active; re-run the verify curl.

---

### Target B — AWS Amplify Hosting, SSR (`J-and-F-Auto-Columbus`)

**CLI auth:** AWS Console access to the Amplify app (no Vercel, no Supabase — AWS-native only).

**Environment (critical):** Amplify SSR compute does NOT inherit Console env vars at request time.
`amplify.yml` bakes them into `.env.production` at build time via this allowlist:

```
AWS_REGION | COGNITO_ | JFAUTO_ | ADMIN_ALLOWED_EMAIL | NEXT_PUBLIC_
```

If you add a new server-read env var, you MUST add its prefix to the `grep -E` line in `amplify.yml`,
or `process.env.*` will be `undefined` in production. Cognito issues (SECRET_HASH, AdminInitiateAuth,
RESET_REQUIRED users) are almost always a missing/incorrect baked env var.

**Deploy (git-driven):**

```bash
git push origin main      # Amplify auto-builds the connected branch using amplify.yml
```

Or in the Amplify Console: select the branch -> "Redeploy this version" / trigger a build.

**Verify:**
- Amplify Console build log shows the `.env.production` write step and a successful `next build`.
- Hit the deployed URL; confirm SSR pages render and Cognito login succeeds.

#### ROLLBACK — AWS Amplify

1. Amplify Console -> the app -> the branch -> **Build history**.
2. Find the last successful build (green) prior to the bad one.
3. Click it -> **Redeploy this version**. Amplify serves that artifact immediately.
4. If rollback is caused by an env-var change, revert the `amplify.yml` allowlist edit and the Console
   env var together, then redeploy.
5. Verify Cognito login and SSR rendering on the restored version.

---

### Target C — Vercel (`nextjs-with-supabase`)

**CLI auth:** `vercel login` (or `VERCEL_TOKEN` in CI).

**Environment:** set in Vercel Project Settings -> Environment Variables (Supabase URL/anon key,
service role for server routes). SSR auth uses `@supabase/ssr` cookie sessions.

**Supabase migrations** — apply before deploying dependent app code:

```bash
supabase db push          # apply migrations under supabase/ to the linked project
```

**Deploy:**

```bash
vercel pull               # sync project env/settings locally (optional)
vercel build              # optional local prod build
git push origin main      # triggers production deploy on the connected branch
# or: vercel --prod       # deploy current dir straight to production
```

**Verify:**
- Vercel dashboard -> Deployments shows the new build "Ready" and "Production".
- Hit the prod URL; confirm auth round-trip (login/logout) and a Supabase-backed page load.

#### ROLLBACK — Vercel

1. Vercel dashboard -> project -> **Deployments**.
2. Locate the last healthy production deployment.
3. Open it -> **... menu** -> **Promote to Production** (instant alias swap, no rebuild).
4. If the bad release shipped a Supabase migration, apply a reversing migration via `supabase db push`
   (Supabase has no auto-down) before/after promoting as appropriate.
5. Verify auth + data load on the restored URL.

---

### Target D — Vite SPA + Supabase backend (`husnafe`)

**Build:**

```bash
npm run build             # tsc -b && vite build  -> outputs dist/
npm run gen:db-types      # regenerate DB types from the linked Supabase project (after schema changes)
```

**Backend / migrations:**

```bash
supabase db push          # apply SQL migrations under migrations/ to the linked project
```

**Deploy:** upload `dist/` to the static host (or push to the host's connected branch). Confirm the
host serves `index.html` with SPA fallback routing.

**Verify:**
- Load the SPA; confirm Supabase auth/session works and a data-backed view renders.
- `npm test` (vitest) green before shipping; RLS-sensitive changes: run the RLS test config.

#### ROLLBACK — Vite/Supabase

1. Re-upload the previous `dist/` artifact (keep the last-good build archived) or revert the host to
   the prior deployment.
2. For schema regressions, author and apply a forward "down" migration, then `supabase db push`.
   If a migration is half-applied, use `supabase migration repair` to fix migration history.
3. Verify SPA load + auth + a data view.

---

## 3. Post-deploy checklist (all targets)

- [ ] Verify command/curl returned healthy.
- [ ] Smoke-test the critical user path (login + one core action).
- [ ] Note the deployed version/commit in the deploy channel.
- [ ] If anything is off, execute the ROLLBACK section above — do not "fix forward" under pressure.
