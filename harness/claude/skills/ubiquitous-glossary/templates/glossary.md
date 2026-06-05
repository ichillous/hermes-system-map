# Glossary — <repo-name>

> Repo-local ubiquitous language. One canonical **Term** per concept, anchored to
> real **Code symbol(s)**. Words in **Aliases-to-avoid** mean the same thing but
> must NOT be used in code, schema, or new docs. `CONFLICT:` notes flag where the
> code and product docs disagree — resolve with a human, don't silently pick.
>
> Source of truth = the schema. When in doubt, the table/model name wins.
> Keep this table alphabetized by Term.

| Term | Definition | Code symbol(s) | Aliases-to-avoid | Notes |
|---|---|---|---|---|
| Account | The billable/ownership boundary that a User logs into work *on*. Holds plan, settings, and owns domain data. | _e.g._ `accounts` table / `Account` model | "workspace", "team" (unless modeled separately) | Distinct from **User** (a person) and **Tenant** (the isolation key). A User may belong to many Accounts. |
| Dealer | A seller organization that owns Listings and is shown to shoppers. The auto-domain specialization of an Account. | _e.g._ `dealers` table, `Dealer` type | "merchant", "store", "seller" | For auto repos (forge614-next, J-and-F): a Dealer *is an* Account in the auth model but the customer-facing noun. CONFLICT-prone with "store". |
| Inventory | The **set/collection** of a Dealer's active Listings. A view or count, not a single row. | _e.g._ `getInventory()`, `inventory` view | "stock" (UI copy only), "inventory item" (means a Listing) | Never use "inventory" for one car — that's a **Listing**. |
| Listing | A single Vehicle published for sale by a Dealer; the unit shoppers browse, filter, and click. | _e.g._ `listings` table, `Listing` type | "post", "ad", "inventory item", "SKU" | One Listing ↔ one **Vehicle**. Carries price/status; the Vehicle carries the physical specs. |
| Org | (Only if modeled distinctly from Account.) A grouping above Accounts, e.g. a multi-location parent. | _e.g._ `organizations` table | "company", "account" (if no separate table) | If there is no `organizations` table, **Org is NOT a term in this repo** — use **Account**. Delete this row if unused. |
| Tenant | The data-isolation key used by RLS / row scoping. Often equals Account, but is the *mechanism*, not the noun users see. | _e.g._ `tenant_id` column, RLS `auth.uid()` policies | "account" (when you mean isolation), "org" | In Supabase repos (husnafe, nextjs-with-supabase): the RLS predicate column. Users never see the word "Tenant". |
| User | A single human identity that authenticates. NOT the thing that owns billing/data. | _e.g._ `auth.users` (Supabase) / Cognito `sub` / `users` table | "account" (when you mean a person), "member", "customer" | Distinct from **Account**. Membership/role lives on a join (e.g. `account_users`, Cognito groups). |
| Vehicle | The physical car and its immutable specs (VIN, make, model, year, trim). | _e.g._ `vehicles` table, `Vehicle` type, `vin` column | "car", "auto", "listing" | A Vehicle exists independent of being for sale; a **Listing** wraps a Vehicle with price/availability. |

<!--
Add repo-specific rows below, keeping alphabetical order. For each term:
  - Definition: one sentence, what it IS in this repo (not aspiration).
  - Code symbol(s): at least one real anchor (table, model, type, enum, route).
    No anchor => it's product language, mark it as such.
  - Aliases-to-avoid: synonyms retired in favor of this canonical term.
  - Notes: use `CONFLICT: doc says X / code says Y` for code↔doc disagreements,
    and `PROPOSED RENAME: ...` for vocabulary you'd like to change later.

Per-repo anchor hints:
  - husnafe (Supabase+Vite): supabase/migrations/*.sql, generated database.types.ts, RLS policies
  - forge614-next (Drizzle+Next+Cloudflare): src/db/schema.ts, drizzle/ migrations, pgTable/sqliteTable
  - J-and-F (Next+Amplify+Cognito): amplify/data/resource.ts model names, Cognito user-pool attributes/groups
  - nextjs-with-supabase (Supabase SSR): supabase/migrations/*.sql, utils/supabase/*, auth.users vs profiles
-->
