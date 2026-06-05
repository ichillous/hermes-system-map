# PII / PCI / Data Classification Matrix — <REPO_NAME>

> Owner: <name> · Last reviewed: <YYYY-MM-DD> · Data substrate: <Supabase | Drizzle/Neon | DynamoDB+Cognito>
> Source of truth for fields: <e.g. supabase/migrations/*.sql · src/db/schema.ts · lib/types.ts>

## Classification key

- **PII** — identifies a natural person (name, email, phone, address, IP, auth subject).
- **PCI** — cardholder data. NOTE: do not store PANs. Stripe holds card data; you keep only
  tokens (`stripe_customer_id`, `payment_intent_id`) which are *not* PCI scope.
- **Sensitive** — special-category / business-confidential (financials, internal notes, location).
- **Public** — safe to expose (slugs, public org names, published event data).

## Data inventory

| # | Data element | Classification | Where stored | Encryption in transit | Encryption at rest | Retention | Access control | Lawful basis |
|---|---|---|---|---|---|---|---|---|
| 1 | `<table.column>` | PII | <store + table> | TLS 1.2+ (<enforced?>) | AES-256 (<provider>) | <e.g. account life + 30d> | <RLS policy / Cognito group / IAM / tenant scope> | <Consent / Contract / Legitimate interest> |
| 2 | `<table.column>` | PCI (token only) | <store> · PAN in Stripe | TLS 1.2+ | AES-256 | <duration> | <who can read> | Contract |
| 3 | `auth.users` / Cognito identity | PII | <Supabase Auth / Cognito user pool> | TLS 1.2+ | AES-256 (provider/KMS) | Until account deletion | Provider-managed; admin via service role / Cognito admin API | Contract |
| 4 | `<...>` | sensitive | | | | | | |
| 5 | `<...>` | public | | n/a | n/a | n/a | public read | n/a |

## Notes per store

### Supabase (husnafe / nextjs-with-supabase)
- Encryption at rest: AES-256 on the underlying AWS RDS volume (Supabase-managed).
- In transit: TLS enforced on the Postgres connection and on the PostgREST/Storage API.
- Access control: Row-Level Security policies are the primary control. List the policies
  protecting each PII table and confirm anon role cannot read PII. The `service_role` key
  bypasses RLS — it must live server-side only (never shipped to the Vite/Next client).
- `auth.users` is Supabase-managed; never mirror its email/phone into a public table unless
  RLS-protected.

### Drizzle + Neon (forge614-next)
- Encryption at rest: AES-256 (Neon). In transit: TLS 1.2+ enforced by Neon; the
  `@neondatabase/serverless` driver uses HTTPS/WSS.
- No DB-level RLS by default — access control is enforced in application code. Every query
  touching tenant data MUST filter on `tenant_id`. Document where that is enforced.
- Stripe: store only `stripe_customer_id` / invoice references; PANs stay in Stripe.

### DynamoDB + Cognito (J-and-F-Auto-Columbus)
- Encryption at rest: DynamoDB server-side encryption (AWS-owned/KMS, AES-256).
- In transit: TLS 1.2+ to the DynamoDB and Cognito endpoints.
- Cognito user pool holds identity PII (email, phone) — treat it as the system of record for
  identity; do not duplicate into Dynamo tables.
- Access control: IAM policy on the SDK credentials + Cognito groups for app authorization.

## Data-subject rights checklist
- [ ] Export path exists for a user's PII (access / portability request).
- [ ] Deletion path covers all stores (DB + auth provider + Stripe customer object + backups policy).
- [ ] Retention windows above are actually enforced (job / policy), not aspirational.
- [ ] Third-party processors documented (Supabase, Neon, AWS, Stripe) with DPAs on file.
