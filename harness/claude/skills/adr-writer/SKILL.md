---
name: adr-writer
description: >-
  Use when a real, hard-to-reverse architectural or technical decision needs to be
  recorded for a Hermes repo (husnafe, forge614-next, J-and-F, nextjs-with-supabase).
  Writes a MADR 4.0 Markdown Any Decision Record. Triggers: "write an ADR", "record
  this decision", "document why we chose X over Y", "architecture decision record",
  "ADR for picking Drizzle vs Prisma", "should this be an ADR", "supersede ADR 0003".
  Captures context, considered options with pros/cons, and the chosen outcome with
  consequences. One decision per file, numbered sequentially under docs/adr/.
---

# ADR Writer (MADR 4.0)

Record architecturally significant decisions as Markdown Any Decision Records so the
*why* survives long after the *what* ships. Use the MADR 4.0 format in
[`templates/madr-template.md`](templates/madr-template.md).

## When to use

Write an ADR ONLY for decisions that are **real and hard to reverse** — the ones a
future maintainer would otherwise reconstruct by archaeology. Good candidates in this
workspace:

- Choosing a persistence/auth approach (e.g. Supabase RLS vs app-layer authz, Drizzle
  vs Prisma, Cognito vs Supabase Auth).
- Hosting/runtime commitments (Cloudflare Workers/Pages for forge614-next, Amplify SSR
  for J-and-F, Vercel-or-not).
- Multi-tenancy isolation strategy, data model boundaries, public API contracts.
- Anything that locks in a vendor, a migration path, or a security boundary.

Do **NOT** write an ADR for:

- Reversible code-level choices (naming, file layout, a helper's internals).
- Routine library bumps or config tweaks with no lasting trade-off.
- Things better captured as a code comment, README note, or ticket.

If unsure, ask: "would changing this later require a migration, a rewrite, or breaking
a contract?" If no, it's not an ADR.

## Method

1. **Confirm it's ADR-worthy** using the test above. If it isn't, say so and suggest a
   lighter home (comment / README / issue) instead of writing one.
2. **Pick the repo and number.** ADRs live per-repo under `docs/adr/`. Find the next
   number by listing existing files:
   ```bash
   ls /Users/isiahchillous/dev/hermes/<repo>/docs/adr/ 2>/dev/null | sort | tail -1
   ```
   Numbers are zero-padded to 4 digits and sequential: `0001`, `0002`, ... Never reuse
   or renumber.
3. **Name the file** `NNNN-kebab-title.md` where the title is a short imperative phrase,
   e.g. `0001-use-supabase-rls-for-tenant-isolation.md`.
4. **Fill the template.** Copy `templates/madr-template.md` and complete every section.
   Drop optional sections you genuinely don't need rather than leaving placeholders.
   List 2+ considered options with honest pros and cons — an ADR with one option is a
   memo, not a decision.
5. **Set status** (see below). New ADRs are usually `proposed` (pending review) or
   `accepted` (already decided).
6. **One decision per file.** If a discussion produced two separable decisions, write
   two ADRs and cross-reference them in "More Information".
7. **Superseding, not editing.** Don't rewrite an accepted ADR when the decision
   changes. Write a new ADR, set the old one's status to `superseded by NNNN`, and set
   the new one's status to `accepted` with a link back in "More Information". Same
   pattern for `deprecated` decisions that aren't replaced by anything.

## Statuses

- `proposed` — drafted, awaiting agreement.
- `accepted` — agreed and in effect.
- `deprecated` — no longer the right call, with no direct replacement.
- `superseded by NNNN` — replaced by a newer ADR; link it.

## Output location convention

```
<repo>/docs/adr/NNNN-kebab-title.md
```

e.g. `husnafe/docs/adr/0001-use-supabase-rls-for-tenant-isolation.md`. Keep ADRs inside
the repo they govern, not in a shared folder, so they travel with the code.

## Worked example

For husnafe (Supabase + Vite), deciding to enforce tenant isolation at the database
layer with Row Level Security rather than in application code:

- File: `husnafe/docs/adr/0001-use-supabase-rls-for-tenant-isolation.md`
- Status: `accepted`
- Considered options: (1) Postgres RLS policies keyed on `auth.uid()` / tenant claim,
  (2) application-layer authorization in the Vite/API code, (3) separate database per
  tenant.
- Decision: RLS, because it keeps the security boundary in one place close to the data,
  survives new query paths, and leverages Supabase's `auth.jwt()` claims — accepting the
  cost of writing and testing policies and some query-planning overhead.

See [`templates/madr-template.md`](templates/madr-template.md) for the full structure to
copy.
