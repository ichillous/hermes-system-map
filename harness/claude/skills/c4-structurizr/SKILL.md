---
name: c4-structurizr
description: >-
  Use when documenting software architecture with the C4 model (context,
  container, component diagrams) for any Hermes repo. Triggers: "C4 diagram",
  "architecture diagram", "system context diagram", "container diagram",
  "Structurizr DSL", "workspace.dsl", "diagram the architecture", "show how the
  system fits together", or "draw the system boundaries". Authors Structurizr
  DSL as the source of truth and commits rendered Mermaid C4 blocks for GitHub.
---

# C4 Architecture (Structurizr DSL + Mermaid)

Author architecture diagrams using the [C4 model](https://c4model.com): a
hierarchy of maps that zoom from the system-in-its-environment down to the code
that runs inside it. Keep a single Structurizr DSL workspace as the source of
truth, and commit equivalent Mermaid `C4Context` / `C4Container` blocks so the
diagrams render natively in GitHub without any tooling.

## When to use

- Onboarding docs that explain "what is this system and what does it talk to".
- Reviewing or proposing a change that crosses a boundary (new service, new
  external dependency, new datastore).
- Any time someone asks for an "architecture diagram" — default to C4 instead of
  an ad-hoc box-and-line drawing.

## The three useful levels

C4 defines four levels; the top three carry almost all the value. Skip Level 4
(code/class diagrams) unless a reviewer explicitly asks — the IDE already shows
the code.

1. **System Context (Level 1)** — one software system in the middle, the people
   (personas) who use it, and the external systems it depends on (Stripe, AWS
   Cognito, Supabase Auth, Cloudflare, etc.). Audience: everyone, including
   non-technical stakeholders. Answer: *what is it and who/what does it touch?*
2. **Container (Level 2)** — zoom inside the system boundary. Each deployable or
   runnable thing is a container: the Next.js app, the Vite SPA, the Postgres
   database, the Cloudflare Worker, the S3 bucket. Audience: developers.
   Answer: *what are the major moving parts and how do they communicate?*
   (Note: "container" is C4 terminology — it does **not** mean Docker.)
3. **Component (Level 3)** — zoom inside one container. Components are the major
   logical building blocks (API route groups, the Drizzle data-access layer, the
   auth module). Audience: developers working in that container. Only draw this
   for containers complex enough to warrant it.

## Method

1. **Pick the system and its boundary.** One `softwareSystem` per workspace is
   the common case. Name the personas and external systems first — they frame
   everything.
2. **Edit the DSL** at `docs/architecture/c4/workspace.dsl` (copy from
   `templates/workspace.dsl`). The DSL is the source of truth: it is
   diff-friendly, lets Structurizr lay out every view from one model, and avoids
   re-drawing relationships per view.
3. **Define views.** At minimum a `systemContext` view and a `container` view.
   Add a `component` view only for a container that needs it.
4. **Render Mermaid for GitHub.** Hand-translate (or keep in sync) the same
   model into `templates/c4-mermaid.md`-style `C4Context` and `C4Container`
   blocks in `docs/architecture/c4/diagrams.md`. GitHub renders Mermaid C4
   blocks inline, so reviewers see the picture in the PR without installing
   `structurizr-cli`. Keep the two in sync; the DSL wins on conflict.
5. **Validate (optional).** If `structurizr-cli` or Docker is available, export
   the DSL to PNG/SVG. Otherwise rely on the Mermaid render in the PR preview.

## Output location convention

```
docs/architecture/c4/
  workspace.dsl     # Structurizr DSL — source of truth (from templates/)
  diagrams.md       # rendered Mermaid C4 blocks for GitHub (from templates/)
```

One `docs/architecture/c4/` directory per repo. For a multi-repo view of the
whole Hermes workspace, add a top-level system per repo and connect them.

## Workspace-specific cheatsheet

Use the real tech of each repo when filling in containers and external systems:

- **husnafe** — Vite SPA (container, the browser app) + Supabase (external
  software system, or model Postgres + Auth + Storage as containers behind a
  Supabase boundary). Relationship: SPA → Supabase JS client over HTTPS.
- **forge614-next** — Next.js app (container) on **Cloudflare** (Workers/Pages),
  **Drizzle** ORM as a component inside the app talking to its database
  container; include Cloudflare platform services (D1/R2/KV) as containers or
  external systems as relevant.
- **J-and-F** — Next.js app on **AWS Amplify Hosting** (SSR), **Cognito** as the
  external identity provider, **S3** as a storage container. Auth flow:
  user → Next.js app → Cognito.
- **nextjs-with-supabase** — Next.js with **Supabase SSR**: Next.js app
  (container) using `@supabase/ssr` to reach Supabase Auth + Postgres
  (containers behind the Supabase boundary), cookies carrying the session.

## Templates

- `templates/workspace.dsl` — a complete, fill-in Structurizr DSL workspace with
  person, softwareSystem, containers, one component, and `systemContext` +
  `container` views plus styling.
- `templates/c4-mermaid.md` — the equivalent diagrams as Mermaid `C4Context`
  and `C4Container` blocks, ready to paste into `diagrams.md`.

## Short example

For **nextjs-with-supabase**, the System Context is: a *User* persona uses the
*Web App* software system, which depends on the external *Supabase* system for
auth and data. The Container view zooms in: *Next.js App* (container) →
*Supabase Auth* and *Supabase Postgres* (containers), session carried in
cookies via `@supabase/ssr`. Encode that once in `workspace.dsl`, mirror it as
two Mermaid blocks in `diagrams.md`, and commit both.
