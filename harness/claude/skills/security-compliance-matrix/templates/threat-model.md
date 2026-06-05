# Threat Model (STRIDE-lite) — <REPO_NAME>

> Owner: <name> · Last reviewed: <YYYY-MM-DD> · Scope: <the app + its data stores>
> STRIDE = Spoofing · Tampering · Repudiation · Information disclosure · Denial of service · Elevation of privilege.

## Assets

List what an attacker would want and what protects it.

| Asset | Why it matters | Primary control |
|---|---|---|
| User PII (profiles / leads / customers) | Privacy + legal exposure | <RLS / tenant filter / IAM> |
| Auth identities (<Supabase Auth / Cognito>) | Account takeover root | Provider MFA + session handling |
| Stripe customer/payment tokens | Financial fraud, refunds | Server-side keys, webhook signature verify |
| Admin / service-role credentials | Full data access, RLS bypass | Server-only env, rotation, least privilege |

## Trust boundaries (diagram placeholder)

Replace with a real diagram (Mermaid below, or export an Excalidraw/Mermaid Chart asset and
link it). Draw the boundaries where data crosses a privilege level.

```mermaid
flowchart LR
  subgraph Public[Untrusted: browser]
    U[User / client app]
  end
  subgraph Edge[Trust boundary: server / edge]
    A[API routes / server actions]
  end
  subgraph Data[Trust boundary: data + identity]
    DB[(Postgres / DynamoDB)]
    AUTH[Auth: Supabase Auth / Cognito]
    STR[Stripe]
  end
  U -->|TLS, session cookie/JWT| A
  A -->|service creds / RLS-scoped| DB
  A -->|admin/SDK creds| AUTH
  A -->|secret key, webhook verify| STR
```

> Mark each arrow with: what authenticates it, what is encrypted, and what could go wrong if
> the boundary is bypassed (e.g. anon key reaching `service_role` operations).

## STRIDE-lite threat table

| # | Asset | Threat (STRIDE category) | Vector | Likelihood (L/M/H) | Impact (L/M/H) | Mitigation | Status |
|---|---|---|---|---|---|---|---|
| 1 | User PII | Information disclosure | Missing/weak RLS or tenant filter | M | H | Audit policies + tests; deny-by-default | <Open / In progress / Done> |
| 2 | Auth identities | Spoofing | Stolen session / weak password reset | M | H | MFA, short sessions, secure cookies | |
| 3 | Service-role / admin creds | Elevation of privilege | Secret leaked to client bundle or repo | L | H | Server-only env, secret scan in CI, rotation | |
| 4 | Stripe webhooks | Tampering | Forged webhook event | L | M | Verify webhook signature; idempotency keys | |
| 5 | App endpoints | Denial of service | Unauthenticated expensive query | M | M | Rate limit / auth gate / pagination | |
| 6 | Audit trail | Repudiation | No log of who changed sensitive data | M | M | Append-only audit log on mutations | |

## Dependency / supply-chain audit notes

Run `scripts/dep-audit.sh <repo-path>` (wraps `npm audit --json`) and record findings here.

| Package | Severity | Advisory | Affected version | Fixed in | Action / owner | Status |
|---|---|---|---|---|---|---|
| `<pkg>` | high | <GHSA-id> | `<range>` | `<version>` | `npm audit fix` / upgrade | <Open / Done> |

- Last `npm audit` run: <YYYY-MM-DD> — totals: <crit> critical / <high> high / <mod> moderate.
- Lockfile committed? <yes/no>  · Dependabot/Renovate enabled? <yes/no>
- Secret scan clean? <yes/no> (no keys, tokens, or `.env` in tree).
- Notable transitive risks / pinned overrides: <notes>

## Re-review triggers
- New data store, auth provider, or payment integration added.
- New external dependency with network/file access.
- Before each release / before a vendor security questionnaire.
