# Deployment Workflow — CI/CD Orchestration

## Forge614 (Cloudflare Workers)

```
1. Pre-flight:
   ├── git fetch origin main → check for unpushed commits
   ├── Check for file corruption (grep -rl '^\s*[0-9]\+\s*|' src/)
   ├── Fix TypeScript/tRPC compatibility issues (v11 API changes)
   └── npm install @opentelemetry/api critters (wrangler deps)

2. Build:
   ├── HOME=/tmp/wrangler-home (bypass EACCES on ~/.config)
   ├── NODE_OPTIONS="--max-old-space-size=1536"
   ├── DATABASE_URL + RESEND_API_KEY (build-time env vars)
   └── npm run build → npx opennextjs-cloudflare build --skipNextBuild

3. Deploy:
   ├── HOME=/tmp/wrangler-home
   ├── CLOUDFLARE_API_TOKEN + CLOUDFLARE_ACCOUNT_ID
   ├── npx wrangler deploy --name forge614-next
   └── Verify: check for "Uploaded" / "Published" in output

4. Verify:
   ├── Hit production URL
   └── Check for 200 status
```

**Known blockers:**
- Turbopack parsing bugs (extra/missing JSX parens)
- OpenNext esbuild OOM (2-phase build workaround)
- .open-next/worker.js import path (handler.mjs vs index.mjs)
- File corruption from automated agents (line-number prefixes)

## Husnafe (Vercel)

```
1. Build:
   ├── npm run build (tsc -b && vite build)
   └── Check for type errors

2. Deploy:
   ├── npx vercel deploy --prod --token "$VERCEL_TOKEN"
   └── Or: push to main (Vercel GitHub integration)

3. Verify:
   └── Check deployment URL
```

**Known blockers:**
- No Vercel token currently configured in this environment
- Vercel CLI may block with COMMIT_AUTHOR_REQUIRED (use GitHub integration instead)

## Husna (Backend — Next.js)

**No deployment config found.** Likely deployed to a VPS or Docker host. Would need:
- Deployment host/platform info
- Deployment credentials
- Dockerfile or deployment script
