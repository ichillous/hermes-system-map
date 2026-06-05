/*
 * Structurizr DSL — C4 model source of truth.
 * Docs: https://docs.structurizr.com/dsl
 *
 * Copy to docs/architecture/c4/workspace.dsl and fill in for the target repo.
 * Render with structurizr-cli (export to mermaid/plantuml/png) if available;
 * otherwise keep docs/architecture/c4/diagrams.md (Mermaid) in sync by hand.
 *
 * The example below is filled in for "nextjs-with-supabase" (Next.js + Supabase
 * SSR). Swap names/tech for the repo you are documenting. See SKILL.md for the
 * per-repo cheatsheet (husnafe, forge614-next, J-and-F, nextjs-with-supabase).
 */

workspace "Web App" "C4 model for the Next.js + Supabase SSR application." {

    model {
        // ---- People (personas) -------------------------------------------
        user = person "User" "An end user of the web application." "Person"

        // ---- External software systems (Level 1 dependencies) ------------
        supabase = softwareSystem "Supabase" "Managed Postgres, Auth, and Storage platform." "External"

        // ---- The system we are documenting -------------------------------
        webApp = softwareSystem "Web App" "Lets users sign in and manage their data." {

            // ---- Containers (Level 2) ------------------------------------
            // A "container" is a separately runnable/deployable thing
            // (an app, a database, a worker) — NOT a Docker container.
            nextApp = container "Next.js App" "Server-rendered UI and route handlers; manages the session via @supabase/ssr." "Next.js / React" "WebApp" {

                // ---- Components (Level 3) inside this container -----------
                // Only model components for containers complex enough to need it.
                authModule   = component "Auth Module" "Wraps @supabase/ssr; reads/writes the session cookie." "TypeScript"
                routeHandlers = component "Route Handlers" "Server actions and API routes that read/write data." "TypeScript"
                uiPages      = component "UI Pages" "React Server/Client components rendering the app." "React"
            }
        }

        // ---- Relationships ----------------------------------------------
        user -> nextApp "Uses (browser, HTTPS)" "HTTPS"
        nextApp -> supabase "Authenticates and reads/writes data" "Supabase JS / PostgREST, HTTPS"

        // Component-level relationships (used by the component view)
        uiPages -> authModule "Checks session"
        uiPages -> routeHandlers "Calls"
        authModule -> supabase "Validates session / signs in" "Auth API"
        routeHandlers -> supabase "Queries data" "PostgREST, RLS-enforced"
    }

    views {
        // ---- Level 1: System Context ------------------------------------
        systemContext webApp "SystemContext" {
            include *
            autolayout lr
            description "The Web App in its environment: who uses it and what it depends on."
        }

        // ---- Level 2: Container ------------------------------------------
        container webApp "Containers" {
            include *
            autolayout lr
            description "The major runnable parts inside the Web App boundary."
        }

        // ---- Level 3: Component (only where it adds value) ---------------
        component nextApp "Components" {
            include *
            autolayout lr
            description "The major building blocks inside the Next.js App container."
        }

        styles {
            element "Person" {
                shape Person
                background #08427b
                color #ffffff
            }
            element "External" {
                background #999999
                color #ffffff
            }
            element "Software System" {
                background #1168bd
                color #ffffff
            }
            element "WebApp" {
                background #438dd5
                color #ffffff
            }
            element "Container" {
                background #438dd5
                color #ffffff
            }
            element "Component" {
                background #85bbf0
                color #000000
            }
        }
    }
}
