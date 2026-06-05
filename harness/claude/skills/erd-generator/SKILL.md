---
name: erd-generator
description: >-
  Use when someone wants an entity-relationship diagram (ERD), a data-model
  diagram, or a visual schema for a Hermes repo — e.g. "generate an ERD",
  "diagram the database", "show table relationships", "Mermaid erDiagram from
  the schema", or "export DBML". Parses live PostgreSQL DDL (Supabase dumps,
  raw SQL) into a Mermaid erDiagram + DBML, and explains how to derive the same
  from Drizzle schema files (forge614-next).
---

# ERD Generator

Generate an entity-relationship diagram from a **live schema** — not by hand,
and not from memory. The diagram stays accurate because it is parsed straight
from the SQL/DDL the database actually runs.

Output is two artifacts:
- a Mermaid `erDiagram` (renders in GitHub/markdown) → `docs/data-model/erd.md`
- a DBML file (imports into dbdiagram.io / dbml-renderer) → `docs/data-model/erd.dbml`

## When to use

- "Generate / update the ERD for husnafe (or forge614-next, J-and-F, etc.)"
- "Diagram the database / show how the tables relate / data model doc"
- Onboarding docs, schema reviews, or after a migration changes relationships.

## The script

`scripts/erd_from_sql.py` — pure standard-library Python 3, no dependencies.
It reads one or more `.sql` files and emits Mermaid (default) or DBML (`--dbml`).

It is built for real Postgres dumps and is robust to:
- quoted / schema-qualified identifiers (`"public"."enrollments"`, `"uuid"`)
- `CREATE TABLE IF NOT EXISTS`
- `--` line comments and `/* … */` block comments
- inline column constraints (`PRIMARY KEY`, `... REFERENCES other(id)`)
- table-level `CONSTRAINT … PRIMARY KEY (…)` / `FOREIGN KEY (…) REFERENCES …`
- separate, multi-line `ALTER TABLE ONLY x ADD CONSTRAINT … FOREIGN KEY …`
  (the form Supabase `db dump` emits) — relationships are deduped.

```
python erd_from_sql.py <schema.sql> [more.sql ...]   # Mermaid -> stdout
python erd_from_sql.py <schema.sql> --dbml           # DBML  -> stdout
python erd_from_sql.py <schema.sql> -o <out.md>      # write to file
```

## Method

### 1. Get a live schema for the repo

| Repo | Stack | Where the schema lives / how to dump it |
|------|-------|------------------------------------------|
| **husnafe** | Supabase + Vite | `husnafe/supabase_schema.sql` (committed). Refresh with `supabase db dump --schema public -f husnafe/supabase_schema.sql`. |
| **nextjs-with-supabase** | Supabase SSR | `supabase db dump --schema public -f /tmp/schema.sql`, then point the script at it. |
| **forge614-next** | Drizzle + Next + Cloudflare | Schema is TypeScript in `forge614-next/src/db/*.ts`. Generate SQL first (below), then run the script. |
| **J-and-F-Auto-Columbus** | Next + Amplify + Cognito | If it has SQL/DDL, point the script at the `.sql`. Cognito user pools are not tables — diagram only the app DB. |

### 2a. Supabase repos — run directly against the dump

```bash
cd /Users/isiahchillous/dev/hermes/husnafe
mkdir -p docs/data-model
python ../.claude/skills/erd-generator/scripts/erd_from_sql.py \
    supabase_schema.sql -o docs/data-model/erd.md
python ../.claude/skills/erd-generator/scripts/erd_from_sql.py \
    supabase_schema.sql --dbml -o docs/data-model/erd.dbml
```

(On the committed `husnafe/supabase_schema.sql` this yields ~36 tables and
~69 relationships, parsed from the `ALTER TABLE … ADD CONSTRAINT … FOREIGN KEY`
section of the dump.)

### 2b. Drizzle repos — emit SQL first, then run the script

The script parses **SQL**, so convert the Drizzle TS schema
(`forge614-next/src/db/schema.ts`, `tenant-table.ts`) to DDL first. Use
drizzle-kit, which already knows the project's config:

```bash
cd /Users/isiahchillous/dev/hermes/forge614-next
# Generates migration .sql files containing CREATE TABLE statements:
npx drizzle-kit generate
# Feed every generated migration to the script (relationships span files):
mkdir -p docs/data-model
python ../.claude/skills/erd-generator/scripts/erd_from_sql.py \
    drizzle/*.sql -o docs/data-model/erd.md
python ../.claude/skills/erd-generator/scripts/erd_from_sql.py \
    drizzle/*.sql --dbml -o docs/data-model/erd.dbml
```

Notes for Drizzle:
- `.references(() => tenants.id)` becomes a real FK in the generated SQL, so the
  multi-tenant `tenant_id → tenants.id` edges show up automatically.
- Pass **all** migration files (glob) so a FK defined in a later migration still
  resolves to its table.
- If you don't keep generated SQL, `drizzle-kit export` (or `push` against a dev
  DB then `supabase db dump`) also produces DDL the script can read.

### 3. Commit the artifacts

Output location convention: **`docs/data-model/erd.md`** (Mermaid) and
**`docs/data-model/erd.dbml`** (DBML) inside the target repo. Add a one-line
header to `erd.md` noting the source and date so reviewers know it's generated:

```markdown
# Data Model ERD
<!-- generated from supabase_schema.sql — do not edit by hand; regenerate with .claude/skills/erd-generator -->
```

## Output example

For a two-table schema (`org`, `users` with `users.org_id → org.id`):

```mermaid
erDiagram
    org {
        uuid id "PK"
        text name
    }
    users {
        uuid id "PK"
        uuid org_id "FK"
        text email
    }
    org ||--|{ users : "org_id"
```

Relationship cardinality: a NOT NULL foreign key renders as `||--|{` (mandatory
one-to-many); a nullable FK renders as `||--o{` (optional).

## Tips

- Multiple inputs are merged: `erd_from_sql.py base.sql migrations/*.sql` builds
  one diagram across files — useful when constraints live in separate migrations.
- Custom Postgres enum types (e.g. `enrollment_status_type`) are kept as the
  attribute type, so the diagram documents domain types too.
- Mermaid only — paste `erd.md` into any GitHub markdown to render. For an image,
  import `erd.dbml` at dbdiagram.io or run `dbml-renderer -i erd.dbml -o erd.svg`.
- Re-run after every migration that adds/removes a table or FK to keep the doc honest.
