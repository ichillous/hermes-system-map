# Incident Runbook: <Failure scenario>

> **Service owner:** @<owner> · **On-call:** @<oncall> · **Escalation:** @<lead> -> @<eng-manager>
> **Last verified:** <YYYY-MM-DD>
> **Affected repo/target:** `<repo-dir>` -> <Vercel | Cloudflare/OpenNext | AWS Amplify | Supabase>
> **Alert sources:** <#alerts channel | provider dashboard | uptime monitor>
> **Severity guide:** SEV1 = full outage / data loss · SEV2 = degraded / partial · SEV3 = minor

Follow this loop top-to-bottom: **alert -> triage -> diagnose -> mitigate -> verify -> postmortem.**
Stay calm, mitigate before fixing forward, and keep a running timeline.

---

## On-call & escalation

| Role | Who | Reach | When |
|------|-----|-------|------|
| Primary on-call | @<oncall> | <pager/Slack DM> | First responder, all alerts |
| Secondary / backup | @<backup> | <pager/Slack DM> | Primary unreachable 10 min |
| Service owner | @<owner> | <Slack/phone> | SEV2+ or domain expertise needed |
| Escalation lead | @<lead> | <phone> | SEV1, or SEV2 unresolved 30 min |
| Eng manager / IC | @<eng-manager> | <phone> | SEV1, external comms, >1h |

Declare an incident in `<#incident channel>` with: severity, one-line impact, who is IC.

---

## Common alerts -> first action

| Alert / symptom | Likely cause | First action | Section |
|-----------------|--------------|--------------|---------|
| 5xx spike after deploy | bad release | ROLLBACK last deploy | Mitigate A |
| `process.env.* undefined` (J&F) | env var not baked into `.env.production` | check `amplify.yml` grep allowlist | Diagnose |
| Cognito login fails / SECRET_HASH / RESET_REQUIRED | missing/wrong Cognito env in Amplify SSR | verify baked Cognito vars; reset user | Diagnose |
| Worker 1101/exception (forge614) | runtime error or missing binding | `wrangler tail`; check KV/R2 bindings | Diagnose |
| DB connection refused / RLS denies | Supabase down, paused, or RLS regression | Supabase status; check recent migration | Mitigate B |
| Vercel deploy stuck / build fail | build error or quota | Vercel dashboard build log | Diagnose |
| Migration half-applied | failed `db push`/`db:migrate` | `supabase migration repair` / Drizzle down | Mitigate B |
| Latency / timeout spike | upstream/provider degradation | check provider status page | Triage |

---

## 1. Triage (first 5 minutes)

- [ ] Acknowledge the alert; post in `<#incident channel>` that you're on it.
- [ ] Assess blast radius: which app, which users, since when? Set severity (SEV1/2/3).
- [ ] Check the relevant **provider status page** (Cloudflare / Vercel / AWS / Supabase) to rule out
      an upstream outage you cannot fix.
- [ ] Note the **most recent deploy** — time and commit. Correlation with onset is the #1 signal.
- [ ] Start a timeline (paste timestamps as you go).

---

## 2. Diagnose

Gather evidence before acting. Per target:

**Cloudflare/OpenNext (`forge614-next`):**
```bash
wrangler tail                      # live logs / exceptions
wrangler deployments list          # what is live, when it shipped
```
Check bindings exist (KV `RATE_LIMITER`, R2 `FORGE_R2`); Queues are intentionally unbound.

**AWS Amplify SSR (`J-and-F-Auto-Columbus`):**
- Amplify Console -> build log: did `.env.production` get written? Is the failing var's prefix in the
  `amplify.yml` `grep -E` allowlist (`AWS_REGION|COGNITO_|JFAUTO_|ADMIN_ALLOWED_EMAIL|NEXT_PUBLIC_`)?
- CloudWatch logs for the SSR compute for stack traces.
- Cognito: confirm user pool / client IDs and SECRET_HASH inputs match the baked env.

**Vercel (`nextjs-with-supabase`):**
- Vercel dashboard -> failing deployment -> Build & Runtime logs.
- Confirm Supabase URL / keys in Project env; check `@supabase/ssr` cookie/session errors.

**Supabase (husnafe & nextjs-with-supabase):**
- Supabase dashboard: project paused? DB up? Recent migration in `migrations/` / `supabase/`?
- Reproduce the failing query; check RLS policy changes.

Form a hypothesis. State it in the incident channel before mitigating.

---

## 3. Mitigate (stop the bleeding — prefer reversible actions)

### Mitigate A — bad deploy (most common)
Execute the **ROLLBACK** from the matching CI/CD runbook:
- Cloudflare: `wrangler rollback [<version-id>]`
- Amplify: Console -> Build history -> last good build -> **Redeploy this version**
- Vercel: Deployments -> last good -> **Promote to Production**
- Vite/Supabase: re-upload prior `dist/`

### Mitigate B — data / migration issue
- Do NOT run destructive fixes on prod without IC sign-off (SEV1).
- Half-applied migration: `supabase migration repair` (Supabase) or author a forward down-migration
  (Drizzle: `npm run db:generate` then `npm run db:migrate`).
- If Supabase is paused/down, restore/unpause; if upstream outage, post status and wait — escalate.

### Mitigate C — env/config
- Restore the previous known-good env var value.
- For J&F: fix the `amplify.yml` allowlist AND the Console value, then redeploy.

---

## 4. Verify recovery

- [ ] Re-run the health check / curl for the affected target.
- [ ] Smoke-test the critical path (login + one core action) as a real user.
- [ ] Error rate / latency back to baseline on the dashboard for 5+ minutes.
- [ ] Post "mitigated" in `<#incident channel>` with the timeline so far.
- [ ] Downgrade severity or close the incident.

---

## 5. Postmortem (within 48h for SEV1/SEV2)

Write a blameless postmortem at `docs/runbooks/postmortems/<YYYY-MM-DD>-<slug>.md`:

- **Summary:** one paragraph — what broke, impact, duration.
- **Timeline:** detection -> triage -> mitigation -> resolution (timestamps).
- **Impact:** users affected, requests failed, data touched.
- **Root cause:** the actual cause, not the symptom.
- **What went well / what didn't.**
- **Action items:** owner + due date each (e.g. "add env prefix to amplify.yml allowlist",
  "add health check alert", "add down-migration to deploy checklist"). Track to completion.
- **Runbook updates:** fix anything in this runbook that was wrong or missing during the incident.
