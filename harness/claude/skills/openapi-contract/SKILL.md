---
name: openapi-contract
description: >-
  Use when authoring or updating an OpenAPI 3.1 contract for a Hermes repo, when
  documenting HTTP endpoints, or when mapping third-party integrations (Stripe,
  Supabase Auth, AWS Cognito, Sentry). Triggers include "write the OpenAPI spec",
  "document the API", "openapi.yaml", "API contract", "contract-first", "describe
  our /api routes", "integration map", "what third parties do we call", or "validate
  the API schema in CI". Derives paths from Next.js app/api routes, Supabase edge
  functions, and server actions; keeps the contract contract-first; wires a linter
  into CI.
---

# OpenAPI Contract + Integration Map

Author a single source-of-truth OpenAPI 3.1 contract for a repo's HTTP surface, plus a
companion integration map listing every third party the service talks to. Contract-first:
the spec is the agreement, the code conforms to it, and CI fails when they drift.

## When to use

- A repo exposes HTTP endpoints (Next.js `app/api/**/route.ts`, Supabase edge functions,
  Express/Hono handlers) and there is no machine-readable contract, or it is stale.
- You are onboarding a new integration and need to record auth method, webhooks, and the
  failure mode in one place.
- A reviewer or client asks "what does this API accept/return?" and "what does it depend on?"

## Output location convention

Write per-repo, never at the Hermes root:

```
<repo>/docs/api/openapi.yaml          # the OpenAPI 3.1 contract
<repo>/docs/api/integration-map.md    # third-party dependency table
```

Example: `forge614-next/docs/api/openapi.yaml`, `husnafe/docs/api/integration-map.md`.

## Method (contract-first, 6 steps)

1. **Enumerate the surface.** Derive every path + method from the repo's actual routes.
   Do not invent endpoints. Use `scripts/list-routes.sh <repo-path>` to scan:
   - Next.js (forge614-next, J-and-F-Auto-Columbus, nextjs-with-supabase):
     each `src/app/api/**/route.ts` or `app/api/**/route.ts` exports `GET`/`POST`/etc.;
     the directory path is the URL path (`[id]` → `{id}`).
   - Supabase (husnafe, nextjs-with-supabase): edge functions under `supabase/functions/<name>`
     map to `/functions/v1/<name>`; also document any PostgREST tables you expose directly.
   - Server actions / RPC: list them under a tagged path even if they are not REST.

2. **Copy the skeleton.** Start from `templates/openapi.yaml`. Fill `info.title`,
   `info.version` (semver, bump on breaking change), and `servers` with the real
   dev/prod URLs for that repo.

3. **Model schemas first.** Define request/response bodies under `components/schemas`
   before wiring paths, so paths only `$ref` them. Mirror the repo's source of truth:
   Drizzle table types (forge614-next), Supabase generated types (husnafe,
   nextjs-with-supabase), or Cognito/Amplify model shapes (J-and-F-Auto-Columbus).

4. **Wire security.** Pick the scheme(s) per repo from `components/securitySchemes`:
   - `bearerAuth` — generic JWT bearer for service-to-service / API tokens.
   - `supabaseAuth` — Supabase Auth JWT (husnafe, nextjs-with-supabase). The token is
     the Supabase access token; RLS enforces row scope server-side.
   - `cognitoAuth` — AWS Cognito user-pool JWT (J-and-F-Auto-Columbus via Amplify).
   Apply per-operation `security:`; leave public endpoints (`/api/public/**`,
   contact/quote forms) with `security: []` and say so explicitly.

5. **Author the integration map.** Copy `templates/integration-map.md` and keep the row
   for each third party this repo actually uses; delete the rest, add any missing. Record
   webhook direction (in = they call us, out = we call them), data shared, and the failure
   mode (what the user sees / what we do when the dependency is down).

6. **Validate in CI.** Lint the spec on every PR so it cannot rot:
   - `npx @redocly/cli lint docs/api/openapi.yaml` (recommended; understands 3.1), or
   - `npx @stoplight/spectral-cli lint docs/api/openapi.yaml`.
   Add the command as a CI step (GitHub Actions / Cloudflare CI for forge614-next,
   Amplify build for J-and-F). Fail the build on errors. See `scripts/list-routes.sh`
   output as a checklist that every live route appears in the contract.

## Keeping it contract-first

- The contract leads. When a route changes, edit `openapi.yaml` in the same PR; the lint
  step is the gate. Optionally generate types/clients from the spec rather than the reverse.
- Version with semver in `info.version`. Additive = minor, breaking = major, and prefix
  the path (`/api/public/v1/...` already does this in forge614-next) for hard breaks.
- One spec per deployable. Do not merge forge614-next and husnafe surfaces into one file.

## Short example

For forge614-next's `src/app/api/leads/capture/route.ts` (a public `POST`):

```yaml
paths:
  /api/leads/capture:
    post:
      tags: [leads]
      summary: Capture an inbound lead from a public form
      security: []   # public, rate-limited
      requestBody:
        required: true
        content:
          application/json:
            schema: { $ref: '#/components/schemas/LeadCaptureInput' }
      responses:
        '201': { description: Lead stored, $ref-ed Lead returned }
        '429': { description: Rate limited }
```

…and its integration-map row notes Supabase (storage), Sentry (error capture), and the
failure mode: "form returns 503 with retry copy; lead is queued client-side."

## Files

- `templates/openapi.yaml` — valid OpenAPI 3.1 skeleton (info, servers, sample GET/POST
  path, `components/schemas`, `securitySchemes` for bearer + supabase + cognito).
- `templates/integration-map.md` — pre-filled table (Stripe, Supabase Auth, AWS Cognito,
  Sentry).
- `scripts/list-routes.sh` — scans a repo and prints candidate paths to put in the contract.
