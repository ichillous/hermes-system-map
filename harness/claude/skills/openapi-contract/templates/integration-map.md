# Integration Map — REPLACE_ME service

Every third party this service talks to. Keep the rows that apply to this repo,
delete the rest, and add any missing. Update in the same PR that adds/changes an
integration. Webhook direction: **in** = they call us, **out** = we call them.

| Name         | Purpose                                  | Auth method                              | Webhook in/out                          | Data shared                                       | Failure mode (what we do / user sees)                                  |
|--------------|------------------------------------------|------------------------------------------|-----------------------------------------|---------------------------------------------------|------------------------------------------------------------------------|
| Stripe       | Payments, subscriptions, checkout        | Secret API key (server) + signed webhooks | In: `checkout.session.completed`, `invoice.*`. Out: REST API calls | Customer email, amount, line items, subscription status | Checkout disabled; show "payments temporarily unavailable"; webhooks retried by Stripe; verify signature, idempotency keys on replay |
| Supabase Auth| User auth, session/JWT issuance, RLS gate | Anon key (client) + service-role (server); JWT bearer | Out: GoTrue REST/SDK calls. In: auth hooks (optional) | Email, hashed password (managed by Supabase), user metadata | Login/signup return 503; cached session still valid until expiry; degrade to read-only public surface |
| AWS Cognito  | User-pool auth for J-and-F (Amplify)     | OAuth2 / user-pool JWT; SECRET_HASH for app client | Out: AdminInitiateAuth / token endpoint. In: Lambda triggers (optional) | Email, username, custom attributes, group membership | Sign-in fails with retry copy; `RESET_REQUIRED` users routed to reset flow; validate JWT against pool JWKS |
| Sentry       | Error + performance monitoring            | DSN (client/server ingest key)            | Out: event ingestion. In: alert webhooks → Slack/email | Stack traces, request metadata, user id (scrub PII), release/env tags | Non-blocking: failures to report are swallowed; app continues; sampling/rate-limit drops excess events |

## Notes

- **Auth method** is how *we* authenticate to the third party (or how they prove a webhook is genuine). Record key storage (env var name, Cloudflare/Amplify secret, Supabase vault).
- **Failure mode** must say both the system behavior (retry, circuit-break, queue) and the user-facing result. Tie each to the corresponding response codes in `openapi.yaml` (e.g. `503`, `429`).
- Keep secrets out of this file. Reference the secret name, never the value.
