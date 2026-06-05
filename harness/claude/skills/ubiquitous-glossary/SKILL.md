---
name: ubiquitous-glossary
description: >-
  Use when authoring or updating a domain glossary, ubiquitous language, or
  shared vocabulary for a repo (DDD ubiquitous-language). Triggers: "what does X
  mean in this codebase", "glossary", "ubiquitous language", "canonical term",
  "we keep calling it both User and Account", "Dealer vs Listing vs Vehicle",
  "tenant vs org vs account", "the docs say Customer but the DB says Account".
  Captures the EXACT vocabulary the code and DB already use, resolves synonyms to
  one canonical term, and flags where code and product docs disagree. Repo-local.
---

# Ubiquitous Glossary (DDD)

Author a **repo-local** glossary that names what the code and database actually
model — not idealized business language. The goal is one canonical term per
concept, anchored to real code symbols, with synonyms explicitly retired.

This is a Domain-Driven Design practice: the ubiquitous language is the shared
vocabulary that appears identically in conversation, product docs, code, and the
schema. Drift between those is a bug.

## When to use

- A repo uses two words for one thing (`User`/`Account`, `org`/`tenant`,
  `Listing`/`Inventory`) and nobody agreed which wins.
- Onboarding: a new contributor asks "what is a Dealer here vs a Vehicle?"
- A spec/PRD uses business words that don't map cleanly to tables or types.
- Before a rename/refactor — pin the vocabulary first so the rename is mechanical.

Do NOT use this to invent aspirational terms. The glossary documents what the
**code and DB already say**; if you want to change a name, that's a separate
refactor — note it in the term's **Notes** as a proposed rename.

## Method

1. **Mine the real vocabulary first.** Read the schema and types before writing
   any definition. Terms come from the code, not your head.

   - husnafe (Supabase + Vite): `supabase/migrations/*.sql`, `src/types` or
     generated `database.types.ts`, RLS policies (policies reveal the
     User/Account/Tenant boundary precisely).
   - forge614-next (Drizzle + Next + Cloudflare): `src/db/schema.ts` (or
     `drizzle/schema.ts`), `drizzle/` migrations, `pgTable`/`sqliteTable` calls.
   - J-and-F (Next + Amplify + Cognito): `amplify/data/resource.ts` (Amplify
     Data / GraphQL model names), Cognito user-pool attributes — Cognito's
     `sub`/groups define the User vs Account split.
   - nextjs-with-supabase (Supabase SSR): `supabase/migrations/*.sql`,
     `utils/supabase/*`, and `auth.users` vs your public profile/account table.

   Useful sweeps (adjust paths per repo):

   ```bash
   rg -n "pgTable|sqliteTable|create table|a\.model\(" --type ts --type sql
   rg -i -n "\b(user|account|tenant|org|dealer|inventory|listing|vehicle)\b" -l
   ```

2. **Group synonyms into concepts.** For each cluster of words, pick ONE
   canonical term. Prefer the term that the **schema** uses (the table/model
   name), because that's the hardest to change and most code already references
   it. Everything else becomes an **Alias-to-avoid**.

3. **Anchor to code symbols.** Every term must cite at least one real symbol:
   a table name, a Drizzle/Amplify model, a TypeScript type, an enum value, or
   a route segment. A term with no code anchor is product language, not
   ubiquitous language — mark it as such.

4. **Flag code/doc disagreement.** When a product doc, Linear issue, or PRD uses
   a word the code contradicts (doc says "Customer", DB says `account`), record
   it in **Notes** as `CONFLICT:` with both sources. Do not silently pick a
   winner — surface it so a human decides.

5. **Alphabetize and keep it flat.** One table, sorted by Term. Use the template.

6. **Keep it repo-local.** One glossary per repo. Concepts genuinely shared
   across repos can be duplicated, but definitions and code anchors are
   per-repo — `Account` in J-and-F (Cognito-backed) is not the same row shape as
   `Account` in husnafe (Supabase-backed).

## Output location

Write to **`docs/glossary.md`** inside the target repo (e.g.
`/Users/isiahchillous/dev/hermes/husnafe/docs/glossary.md`). Start from
[`templates/glossary.md`](templates/glossary.md), keep the seed rows that apply,
delete the ones that don't, and add repo-specific terms.

## Example

For forge614-next, after reading `src/db/schema.ts` and finding a `listings`
table that references `dealers`, with no `inventory` table:

| Term | Definition | Code symbol(s) | Aliases-to-avoid | Notes |
|---|---|---|---|---|
| Listing | A single vehicle published for sale by a Dealer; the unit shown to shoppers. | `listings` (Drizzle `pgTable`), `Listing` type | "post", "ad", "inventory item" | One Listing references exactly one Vehicle. |
| Inventory | The *set* of a Dealer's active Listings — a view/count, not a row. | `getInventory()` query; no table | "stock" (use only in UI copy) | CONFLICT: PRD calls each car an "inventory item"; code reserves Inventory for the collection. Canonical = Listing for the item. |

The disagreement between the PRD ("inventory item") and the schema (`listings`)
is exactly what the glossary exists to pin down.
