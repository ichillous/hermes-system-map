# Architecture — C4 (rendered)

> Source of truth: [`workspace.dsl`](./workspace.dsl) (Structurizr DSL).
> The Mermaid blocks below mirror that model so GitHub renders the diagrams
> inline in PRs. If the two disagree, the DSL wins — update Mermaid to match.

These examples are filled in for **nextjs-with-supabase** (Next.js + Supabase
SSR). Swap names/tech for the repo you are documenting; see `SKILL.md` for the
per-repo cheatsheet.

## Level 1 — System Context

```mermaid
C4Context
    title System Context — Web App

    Person(user, "User", "An end user of the web application.")
    System(webApp, "Web App", "Lets users sign in and manage their data.")
    System_Ext(supabase, "Supabase", "Managed Postgres, Auth, and Storage.")

    Rel(user, webApp, "Uses", "HTTPS")
    Rel(webApp, supabase, "Authenticates and reads/writes data", "Supabase JS / PostgREST, HTTPS")

    UpdateLayoutConfig($c4ShapeInRow="3", $c4BoundaryInRow="1")
```

## Level 2 — Container

```mermaid
C4Container
    title Container — Web App

    Person(user, "User", "An end user of the web application.")

    System_Boundary(webApp, "Web App") {
        Container(nextApp, "Next.js App", "Next.js / React", "Server-rendered UI and route handlers; manages the session via @supabase/ssr.")
    }

    System_Boundary(sb, "Supabase") {
        ContainerDb(auth, "Supabase Auth", "GoTrue", "Issues and validates sessions.")
        ContainerDb(db, "Supabase Postgres", "PostgreSQL", "Application data, RLS-enforced.")
    }

    Rel(user, nextApp, "Uses", "HTTPS")
    Rel(nextApp, auth, "Signs in / validates session", "Auth API, cookie")
    Rel(nextApp, db, "Reads/writes data", "PostgREST, RLS")

    UpdateLayoutConfig($c4ShapeInRow="2", $c4BoundaryInRow="2")
```

## Level 3 — Component (Next.js App)

Only include a component diagram for containers complex enough to warrant it.

```mermaid
C4Component
    title Component — Next.js App

    System_Ext(supabase, "Supabase", "Auth + Postgres.")

    Container_Boundary(nextApp, "Next.js App") {
        Component(uiPages, "UI Pages", "React", "Server/Client components rendering the app.")
        Component(authModule, "Auth Module", "TypeScript", "Wraps @supabase/ssr; manages the session cookie.")
        Component(routeHandlers, "Route Handlers", "TypeScript", "Server actions and API routes.")
    }

    Rel(uiPages, authModule, "Checks session")
    Rel(uiPages, routeHandlers, "Calls")
    Rel(authModule, supabase, "Validates session / signs in", "Auth API")
    Rel(routeHandlers, supabase, "Queries data", "PostgREST, RLS")

    UpdateLayoutConfig($c4ShapeInRow="2", $c4BoundaryInRow="1")
```

<!--
Mermaid C4 element reference:
  Person(alias, "Label", "Desc")          Person_Ext(...)
  System(alias, "Label", "Desc")          System_Ext(...)   SystemDb(...)
  Container(alias, "Label", "Tech", "Desc")  ContainerDb(...)  ContainerQueue(...)
  Component(alias, "Label", "Tech", "Desc")  ComponentDb(...)
  System_Boundary(alias, "Label") { ... }    Container_Boundary(alias, "Label") { ... }
  Rel(from, to, "Label", "Tech")          BiRel(...)  Rel_Up/Down/Left/Right(...)
-->
