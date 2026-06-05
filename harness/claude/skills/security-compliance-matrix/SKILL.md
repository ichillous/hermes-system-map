---
name: security-compliance-matrix
description: >-
  Use when authoring or updating a security & compliance matrix for a Hermes
  repo — mapping where PII/PCI/sensitive data actually lives (Supabase tables,
  Cognito user pools, DynamoDB, Stripe), documenting encryption posture in
  transit and at rest, building a lightweight STRIDE-style threat model, or
  capturing dependency/audit findings. Triggers: "PII matrix", "data
  classification", "compliance matrix", "threat model", "STRIDE", "where does
  PII live", "encryption at rest", "data inventory", "lawful basis", "GDPR/CCPA
  data map", "npm audit writeup", "security review doc".
---

# Security & Compliance Matrix

Author a security/compliance baseline for one repo: a **PII/PCI data matrix**, an
**encryption posture** read (in transit + at rest), a **lightweight threat model**,
and **dependency/audit notes**. The goal is a living document a reviewer or auditor
can read in ten minutes and trust.

## When to use

- A repo handles personal data (customer names, emails, phones, addresses) and
  there is no current data map.
- Before a launch, a vendor security questionnaire, or a privacy review.
- After adding a new data store, auth provider, or payment integration.
- When asked to "do a security writeup", "classify our data", or "threat model X".

## Workspace data-store cheat sheet

Each Hermes repo has a different data + auth substrate. Start the matrix from the
right substrate:

| Repo | Data store | Auth | Payments | Encryption-at-rest owner |
|---|---|---|---|---|
| `husnafe` | Supabase Postgres (RLS) | Supabase Auth (`auth.users`) | Stripe | Supabase / AWS RDS (AES-256) |
| `nextjs-with-supabase` | Supabase Postgres (SSR) | Supabase Auth + cookies | — | Supabase / AWS RDS (AES-256) |
| `forge614-next` | Postgres via Drizzle (Neon serverless) | app `portal_users` / app-managed | Stripe (`invoices`) | Neon (AES-256) |
| `J-and-F-Auto-Columbus` | DynamoDB (cars/leads/settings tables) | AWS Cognito user pool | — | DynamoDB (KMS, AES-256) |

Real PII-bearing tables observed in the repos (confirm before trusting — schemas drift):
- `husnafe`: `profiles.email`, `org_applications.email`, plus `auth.users` (Supabase-managed).
- `forge614-next`: `customers.{name,email,phone}`, `dealer_leads.{name,email,phone}`,
  `recon_vendors.{name,email,phone}`, `locations.{address,phone}`, `employees.{name,email}`,
  `portal_users.{email,name}`, `work_orders.customer_name`.
- `J-and-F-Auto-Columbus`: leads table `{name,email,phone}`, settings `{phone,email,address}`,
  plus Cognito-held identity attributes (email, phone) — never duplicate Cognito PII into Dynamo.

## Method

1. **Inventory data elements.** Enumerate every field that could be personal,
   financial, or sensitive. Pull table/column names from the source of truth:
   - Supabase: `husnafe/supabase/migrations/*.sql` and the live schema.
   - Drizzle: `forge614-next/src/db/schema.ts`.
   - DynamoDB/Cognito: `J-and-F-Auto-Columbus/lib/types.ts` + `lib/data.ts`.
   Use `scripts/scan-pii.sh <repo-path>` to grep candidate fields fast, then
   curate by hand — the script over-reports on purpose.

2. **Classify** each element: `PII` / `PCI` / `sensitive` / `public`. Note that
   card data should never touch your DB — Stripe holds PANs; you store only a
   `stripe_customer_id` / `payment_intent_id` (a token, not PCI scope).

3. **Map storage + crypto.** For each element record: where stored, encryption in
   transit (TLS version / enforced?), encryption at rest (provider + algorithm),
   retention, access control (RLS policy? Cognito group? IAM?), and lawful basis.

4. **Threat model (STRIDE-lite).** For each asset and trust boundary, list threat,
   vector, likelihood, impact, mitigation, status. Keep it to the assets that
   matter; a focused 12-row table beats an exhaustive 80-row one.

5. **Dependency audit.** Run `scripts/dep-audit.sh <repo-path>` (wraps `npm audit
   --json` + a license/secret sniff) and record high/critical findings, the fix,
   and an owner. Re-run before each release.

6. **Write the docs** using the templates, fill placeholders, and commit under the
   output location below.

## Output location

Write to the **target repo's** docs tree, not the Hermes root:

```
<repo>/docs/security/pii-matrix.md
<repo>/docs/security/threat-model.md
```

Cross-repo program-level rollups (rare) go to
`/Users/isiahchillous/dev/hermes/docs/security/<topic>.md`.

## Templates & scripts

- `templates/pii-matrix.md` — data-element classification + encryption + retention table.
- `templates/threat-model.md` — STRIDE-lite table, trust-boundary diagram placeholder,
  dependency-audit notes section.
- `scripts/scan-pii.sh` — greps a repo for candidate PII columns/fields.
- `scripts/dep-audit.sh` — runs `npm audit --json` and summarizes high/critical.

## Short example (forge614-next, one row)

PII matrix row:

| Data element | Classification | Where stored | In transit | At rest | Retention | Access control | Lawful basis |
|---|---|---|---|---|---|---|---|
| `customers.email` | PII | Postgres (Neon) `customers` table | TLS 1.2+ (Neon enforced) | AES-256 (Neon) | Until account deletion + 30d | App tenant scoping on `tenant_id`; no public read | Contract (service delivery) |

Threat-model row:

| Asset | Threat (STRIDE) | Vector | Likelihood | Impact | Mitigation | Status |
|---|---|---|---|---|---|---|
| Customer table | Information disclosure | Missing tenant filter in a query | Med | High | Enforce `tenant_id` predicate + tests; review all raw SQL | In progress |
