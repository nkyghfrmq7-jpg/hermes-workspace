# CLAUDE.md

Guidance for AI assistants (Claude Code and others) working in the **Hermes
Workspace** repository. Read this before making changes — it captures the
architecture, conventions, and gotchas that are not obvious from any single
file.

---

## 1. What this project is

**Hermes Workspace** is the desktop/web **control center for a Hermes Agent** —
chat, files, memory, skills, terminal, jobs, MCP, a multi-agent dashboard, and a
persistent **Swarm** of workers, all in one interface. It is *not* a chat
wrapper; it is a full front-end + Node server that pairs with a separate
**Hermes Agent** backend.

- **Package:** `hermes-workspace` (`package.json`), version `2.3.0`, MIT, private.
- **Runtime model:** the Workspace is the **UI + BFF**; the **Hermes Agent** is
  the **brain**. They talk over HTTP on localhost (or any reachable network).
- **Zero-fork:** runs against **vanilla `NousResearch/hermes-agent`** — no fork
  required. Features that need upstream endpoints degrade gracefully to
  "portable mode" or show a capability-gate placeholder instead of failing.

### The three services

| Service | Default port | Provides |
|---|---|---|
| **Hermes Workspace** (this repo) | `3000` | The UI + its own API routes (BFF) |
| **Hermes Agent gateway** | `8642` | `/health`, `/v1/chat/completions`, `/v1/models`, jobs, streaming |
| **Hermes Agent dashboard** | `9119` | sessions, skills, config, cron, env, analytics |

The Workspace **probes** both backends at startup and unlocks features based on
what responds (see §6). If only the gateway is up → chat works, extended
features show "Not Available". If neither is up → portable mode.

---

## 2. Naming contract — READ THIS FIRST

The product was renamed **Claude → Hermes**. This is the single most important
convention in the repo.

- **Canonical, product-facing names:** `Hermes Workspace`, `Hermes Agent`,
  `Swarm`, `Hermes Kanban`, `HERMES_HOME`, `~/.hermes`. Use these in all **new**
  UI copy, docs, comments, tests, and identifiers.
- **`claude-*` / `CLAUDE_*` identifiers are legacy residue kept on purpose.**
  The codebase is full of them — `CLAUDE_HOME`, `claudeApiUrl`,
  `readClaudeModelsJson()`, `claude-avatar.webp`, `claude-theme` storage key,
  `.env` `CLAUDE_*` vars, etc. They are retained for **back-compat and cache
  stability**. **Do not blindly rename them** — you will break persisted state,
  cached assets, and pre-rename deployments.
- **Env vars and paths use `HERMES_*` primary with `CLAUDE_*` fallback.** The
  established pattern is:
  ```ts
  const CLAUDE_HOME =
    process.env.HERMES_HOME ?? process.env.CLAUDE_HOME ?? path.join(os.homedir(), '.hermes')
  ```
  New env vars should be `HERMES_*`; add a `CLAUDE_*` fallback only when
  preserving compatibility with an existing name.
- Asset filenames such as `public/claude-avatar.webp` carry an inline comment:
  *"avatar filename retained for cache stability — do not rename without
  coordinated cache-bust."* Respect those.

Rule of thumb: **new work = Hermes naming; existing `claude-*` = leave it unless
you are deliberately doing a coordinated migration.** See
`docs/hermes-workspace-naming-contract.md`.

> Note on identity: if asked which model you are, answer with your configured
> model id; never bake a model id into commits, PRs, code, or comments.

---

## 3. Tech stack

- **Framework:** [TanStack Start](https://tanstack.com/start) (SSR React) +
  **TanStack Router** (file-based routing) + **TanStack Query**.
- **UI:** React 19, **Tailwind CSS v4** (`@tailwindcss/vite`), Base UI, Framer
  Motion / `motion`, HugeIcons + Lobe icons, Recharts, Monaco editor, xterm.js
  terminal, `react-three/fiber` + drei (HermesWorld / playground WebGL).
- **State:** **Zustand** stores (`src/stores/`).
- **Validation:** **Zod**.
- **Build:** **Vite 7** (see the large `vite.config.ts`). Server entry for
  production is `server-entry.js` → `dist/server/server.js`.
- **Package manager:** **pnpm** (v10 in CI). **Node.js 22+** required.
- **Tests:** **Vitest** (unit, colocated) + **Playwright** (e2e in `e2e/`).
- **Lint/format:** ESLint (`@tanstack/eslint-config`) + Prettier.
- **Desktop:** **Electron** (`electron/main.cjs`) via electron-builder.
- **Language:** TypeScript, `strict: true`, path alias `@/*` → `src/*`.

---

## 4. Repository layout

```
hermes-workspace/
├── src/                     # The application (810+ .ts/.tsx files)
│   ├── routes/              # TanStack file-based routes (pages + /api endpoints)
│   ├── screens/             # Screen components rendered by routes (19 screens)
│   ├── components/          # Reusable UI + feature components (68 groups)
│   ├── server/              # Node/BFF backend logic (gateway probing, swarm, mcp, auth…)
│   ├── stores/              # Zustand global state
│   ├── hooks/               # React hooks (use-settings, use-feature-available, …)
│   ├── lib/                 # Framework-agnostic utils (gateway-api, feature-gates, i18n, theme)
│   ├── types/              # Shared TS types (note: types/mcp-input.ts is SERVER-ONLY)
│   ├── utils/
│   ├── routeTree.gen.ts     # GENERATED by TanStack Router — do not hand-edit
│   ├── router.tsx           # Router instance
│   ├── styles.css           # Global styles (large)
│   └── scifi-theme.css
├── electron/                # Electron desktop app (main.cjs, server bundle)
├── e2e/                     # Playwright specs
├── docs/                    # Extensive design/spec docs (swarm, mcp, docker, troubleshooting…)
├── agents/                  # Swarm worker profiles (orchestrator, builder, reviewer, qa, …)
├── skills/                  # Workspace skills (e.g. workspace-dispatch)
├── memory/                  # Agent memory notes + goals (markdown)
├── scripts/                 # Dev/ops scripts (installers, smoke tests, swarm sweeps)
├── public/                  # Static assets (claude-* names retained for cache stability)
├── macos/ nix/ docker/      # Platform packaging
├── swarm.yaml               # Swarm worker roster / routing (source of truth)
├── AGENTS.md                # Swarm worker contract (runtime agent roster)
├── server-entry.js          # Production HTTP server (static + SSR + security guards)
├── vite.config.ts           # Build + dev server (auto-starts agent, proxies, COOP/COEP)
├── Dockerfile / docker-compose*.yml
└── README.md / CHANGELOG.md / CONTRIBUTING.md / SECURITY.md
```

### `src/screens/` (one screen per major surface, 19 screens)

Each screen dir usually holds a `*-screen.tsx` entry plus local `components/`,
`hooks/`, `lib/` subfolders. The entry filename is usually `<name>-screen.tsx`
but not always (noted below) — check the dir when wiring a route.

| Screen | Entry | Purpose |
|---|---|---|
| `chat` | `chat-screen.tsx` | Core chat surface — streaming, sessions, tools. Rich support: `chat-queries.ts`, `chat-events.ts`, `chat-ui.ts`, `types.ts`. |
| `dashboard` | `dashboard-screen.tsx` | Home dashboard: metric widgets, sessions, model mix, cost. |
| `agents` | `agents-screen.tsx` | Agent roster/registry; also holds `operations-screen.tsx` + `agent-presets.ts`. |
| `gateway` | `agents-screen.tsx`, `conductor.tsx` | Agent Hub / orchestration; `conductor.tsx` is the mission conductor (home/preview/active/complete phases). |
| `swarm` | `swarm-screen.tsx` | Swarm monitoring dashboard (crew status, metrics, terminals). |
| `swarm2` | `swarm2/*` | Next-gen swarm UI — kanban, live chat, activity feed, artifacts, orchestrator/worker cards, memory panel. |
| `crew` | `crew-screen.tsx` | Live crew-member status board via `use-crew-status`. |
| `tasks` | `tasks-screen.tsx` | Local kanban task board (`task-card`, `task-dialog`), backed by `task-store`. |
| `jobs` | `jobs-screen.tsx` | Background/cron job management. |
| `mcp` | `mcp-screen.tsx` | MCP server management + marketplace/install + OAuth. |
| `skills` | `skills-screen.tsx` | Skills catalog (installed + marketplace); `workspace-skills-screen.tsx`. |
| `memory` | `memory-browser-screen.tsx` | Memory browsing; also `external-memory-browser-screen.tsx`, `knowledge-browser-screen.tsx`. |
| `files` | `files-screen.tsx` | Workspace file browser/explorer. |
| `settings` | `providers-screen.tsx` | Settings — primarily provider configuration. |
| `profiles` | `profiles-screen.tsx` | Provider/auth profile management + monitoring. |
| `echo-studio` | `echo-studio-screen.tsx` | Prompt-driven AI UI/artifact/dashboard generator. |
| `agora` | `agora-screen.tsx` | Community "lobby" — spatial world canvas with online users + chat. |
| `playground` | `playground-screen.tsx` | Interactive game surface — Hermes World embed/landing, NPCs, admin. |
| `vt-capital` | `vt-capital-screen.tsx` | Tenant-specific worker + notes dashboard. |

### `src/stores/` (Zustand — persisted where noted)

| Store | Holds |
|---|---|
| `chat-store` | Live chat messages + streaming reducer (message/chunk/thinking/tool events); debounced persistence. |
| `chat-activity-store` | Agent activity state (idle/reading/thinking/responding/tool-use/orchestrating), merging local UI + polled gateway activity. |
| `agent-swarm-store` | Live gateway session list with derived swarm status + staleness; polling lifecycle. |
| `mission-store` | Active mission: goal, plan, team, lifecycle, artifacts, checkpoints/history (persisted). |
| `task-store` | Local kanban tasks (status/priority/tags/assignee), localStorage-only, no backend. |
| `session-model-store` | Per-session model override, keyed by `sessionKey` (persisted). |
| `terminal-panel-store` | Terminal panel open state, height, tabs, active tab (persisted). |
| `workspace-store` | Layout/UI: sidebar + file-explorer collapse, chat focus mode, active sub-page, mobile composer/keyboard state (persisted). |

### `src/components/` (reusable UI + feature groups — highlights)

- `ui/` — design-system primitives (button, dialog, input, menu, command,
  scroll-area, switch, autocomplete, spinners…).
- `prompt-kit/` — chat-message rendering toolkit: `markdown.tsx`, `message.tsx`,
  `prompt-input.tsx`, `chat-container.tsx`, `tool.tsx`/`tool-indicator.tsx`,
  `thinking*.tsx`, `code-block/`.
- `agent-chat/`, `agent-view/`, `agent-swarm/`, `swarm/` — agent/swarm surfaces
  (chat modal, stream/inspection panels, spatial visualization, workspace panes).
- `terminal/` — xterm panels (`terminal-panel`, `terminal-workspace`, mobile input).
- Feature widgets: `settings/` + `settings-dialog/`, `file-explorer/`,
  `memory-viewer/`, `cron-manager/`, `inspector/`, `usage-meter/`,
  `onboarding/`, `search/`, `avatars/`, `auth/`, `mobile-prompt/`.
- Shell pieces: `workspace-shell.tsx` (main layout frame), `command-palette.tsx`,
  `mobile-tab-bar.tsx`, `theme-toggle.tsx`, `error-boundary.tsx`,
  `global-shortcut-listener.tsx`.

### `src/server/` (BFF backend — highlights)

- `gateway-capabilities.ts` — probes gateway/dashboard, resolves URLs with
  precedence: **runtime override** (`~/.hermes/workspace-overrides.json`) →
  `HERMES_API_URL`/`HERMES_DASHBOARD_URL` env → localhost defaults.
- `claude-api.ts`, `claude-dashboard-api.ts`, `chat-backends.ts`,
  `openai-compat-api.ts`, `responses-api.ts` — backend adapters.
- `auth-middleware.ts` — `isAuthenticated(request)` guard used by API routes.
- `swarm-*.ts` — the Swarm subsystem (roster, missions, kanban, lifecycle,
  checkpoints, notifications, model resolver, memory).
- `mcp-*` and `mcp-hub/` — MCP catalog/marketplace/sources, SSRF guard, trust.
- `rate-limit.ts`, `hermes-config-*`, `local-provider-discovery.ts`,
  `terminal-sessions.ts` + `pty-helper.py` (terminal via Python PTY).

### `src/lib/` (shared, browser-safe utils — highlights)

`gateway-api.ts`, `feature-gates.ts`, `provider-catalog.ts`, `model-info.ts`,
`theme.ts`, `i18n.ts`, `agent-personas.ts`, `cron-api.ts`, `jobs-api.ts`,
`tasks-api.ts`.

---

## 5. Routing model (TanStack Start)

Routing is **file-based** under `src/routes/`. The route tree is **generated**
into `src/routeTree.gen.ts` — **never hand-edit that file**; it regenerates when
route files change (do not add it to the vite `watch.ignored` list, per the note
in `vite.config.ts`).

### Page routes → screens → capability gates

The canonical page-route pattern (see `src/routes/mcp.tsx`):

```tsx
export const Route = createFileRoute('/mcp')({ ssr: false, component: McpRoute })

function McpRoute() {
  usePageTitle('MCP Servers')
  const native = useFeatureAvailable('mcp')
  if (!native) return <BackendUnavailableState feature="MCP Servers" description={getUnavailableReason('mcp')} />
  return <McpScreen />
}
```

So a page route: sets the title, checks backend capability via
`useFeatureAvailable(...)`, renders `<BackendUnavailableState>` when the required
upstream endpoint is missing, otherwise renders the screen from `src/screens/`.
Most interactive routes set `ssr: false`. **Routes are thin adapters — the logic
lives in the screen.**

Dynamic + special routes: `$` denotes a dynamic segment
(`src/routes/chat/$sessionKey.tsx`), `$.tsx` is the catch-all, and
`chat/index.tsx` `beforeLoad`-redirects to the last session. The root shell is
`src/routes/__root.tsx` (`createRootRoute`) — it defines the `<html>`/`<head>`
document, global CSP, theme/splash bootstrap scripts, PWA meta, and `RootLayout`
(QueryClientProvider, onboarding/login gating via `getRootSurfaceState`,
`WorkspaceShell`, `<Outlet/>`, and global overlays).

### API routes

API endpoints live under `src/routes/api/**` and use the server-handler form
(see `src/routes/api/models.ts`):

```ts
export const Route = createFileRoute('/api/models')({
  server: {
    handlers: {
      GET: async ({ request }) => {
        if (!isAuthenticated(request)) return json({ ok: false, error: 'Unauthorized' }, { status: 401 })
        // …
        return json({ ok: true, /* … */ })
      },
    },
  },
})
```

Conventions for API routes:
- **Guard with `isAuthenticated(request)`** and return `401` when it fails.
- Return JSON via `json()` from `@tanstack/react-start`.
- Read Hermes config/state from `~/.hermes` (`HERMES_HOME ?? CLAUDE_HOME ?? ~/.hermes`).
- Prefer graceful degradation (try/catch → sensible fallback / `503`) over
  throwing; features are capability-gated, not hard failures.

### `-` prefix = excluded from routing

Any file or directory under `src/routes/` whose name starts with `-` is
**ignored by the route generator**. This is how tests and non-route helpers are
colocated next to routes, e.g. `src/routes/api/-models.test.ts`,
`src/routes/api/-send-stream-live-tools.ts`. Follow this when adding tests or
helpers beside a route.

---

## 6. Backend capability model (feature gates)

Features are unlocked by probing the backends, not assumed. `src/lib/feature-gates.ts`
defines the gated features:

`sessions`, `skills`, `memory`, `config`, `jobs`, `mcp`, `mcpFallback`, `kanban`.

- The client checks availability with `useFeatureAvailable(feature)` /
  `getUnavailableReason(feature)` and renders `BackendUnavailableState` when down.
- **Do not import `gateway-capabilities.ts` into browser/client code** — it
  transitively imports `node:sqlite` and cannot be bundled for the browser.
  Client-side gating goes through `feature-gates.ts` + hooks.
- **`Conductor`** missions use the dashboard mission API when present and fall
  back to Workspace-native Swarm dispatch (`mode: native-swarm`) otherwise —
  preserving zero-fork behavior.

---

## 7. Development workflows

```bash
pnpm install            # install deps (Node 22+, pnpm 10)
cp .env.example .env    # then set HERMES_API_URL (default http://127.0.0.1:8642)

pnpm dev                # Vite dev server on http://localhost:3000
                        #   auto-starts a local hermes-agent gateway if it can find one
                        #   (disable with HERMES_WORKSPACE_AUTO_START_AGENT=false)
pnpm build              # production build → dist/
pnpm start              # run built server (server-entry.js)
pnpm preview            # vite preview

pnpm test               # vitest run (unit)
pnpm lint               # eslint
pnpm format             # prettier
pnpm check              # prettier --write . && eslint --fix  (format + autofix)
npx tsc --noEmit        # type check (there is NO `typecheck` npm script)

pnpm start:all          # concurrently: hermes gateway run + pnpm dev
```

Electron:

```bash
pnpm electron:dev            # run desktop app in dev
pnpm electron:build[:mac|:win]  # bundle server + package installer
```

### CI (`.github/workflows/ci.yml`)

On PRs and pushes to `main`/`production`: **Build & Lint** job (pnpm install →
lint → `tsc --noEmit` → `pnpm build` → verify `dist/`) then a **Test** job
(`pnpm test`). Lint/typecheck/test steps are `continue-on-error`, but **`pnpm
build` must pass** (it fails the job). There are also `docker-publish.yml` and
`security.yml` workflows. Before opening a PR, make sure `pnpm build` succeeds
and `npx tsc --noEmit` is clean.

### Verifying the backend pairing

```bash
curl http://127.0.0.1:8642/health      # gateway → {"status":"ok"}
curl http://127.0.0.1:9119/api/status  # dashboard metadata
curl http://127.0.0.1:3000/api/sessions # workspace BFF (after boot)
```

If `/api/sessions` already returns data but the UI says "Offline", **refresh/
reprobe the UI — do not start a second gateway.**

---

## 8. Code conventions

- **Prettier** (`prettier.config.js`): **no semicolons**, **single quotes**,
  **trailing commas everywhere** (`all`). Run `pnpm check` before committing.
- **ESLint**: `@tanstack/eslint-config`. Notable custom rule — screens and
  components **must not import `@/types/mcp-input`** (it carries unmasked
  secrets and is server-only); import `McpClientInput` from `@/types/mcp`
  instead. Keep the server-only/client split intact.
- **Imports:** use the `@/` alias for `src/` (`@/components/...`,
  `@/lib/...`). It is wired in `tsconfig.json`, `vite-tsconfig-paths`, and vitest.
- **TypeScript:** `strict: true`. `noUnusedLocals`/`noUnusedParameters` are
  **off**, but `noFallthroughCasesInSwitch` and
  `noUncheckedSideEffectImports` are **on**.
- **`process.env` in the browser:** the vite `client-process-env` plugin rewrites
  `process.env.*` in **client** bundles (e.g. `process.env` → `{}`). Server
  bundles keep real `process.env` for Docker runtime vars. Do **not** add a
  blanket `define: { 'process.env': {} }` — it breaks server env access in Docker.
- **Match surrounding style.** This is a large, opinionated codebase; mirror the
  patterns in the file/module you are editing rather than introducing new ones.

---

## 9. Testing

- **Unit:** Vitest, colocated as `*.test.ts` / `*.test.tsx` (~113 files across
  `src/`). Run `pnpm test`. React tests rely on `deps.inline` in the vitest
  config (react/react-dom forced through one transform pipeline) — do not remove
  it. Tests colocated under `src/routes/**` use the `-` prefix so they are not
  treated as routes.
- **e2e:** Playwright specs in `e2e/` (chat flicker/dup, thinking state,
  conductor mobile rendering). Chromium is preinstalled in this environment
  (`PLAYWRIGHT_BROWSERS_PATH=/opt/pw-browsers`); do **not** run
  `playwright install`.
- When you change a route/server module that has an adjacent `-*.test.ts` or
  `*.test.ts`, update/extend that test.

---

## 10. Environment & security

Copy `.env.example` → `.env`. Key variables (all `HERMES_*` with `CLAUDE_*`
legacy fallbacks honored):

| Var | Purpose |
|---|---|
| `HERMES_API_URL` | Gateway URL (default `http://127.0.0.1:8642`) |
| `HERMES_DASHBOARD_URL` | Dashboard URL (unlocks sessions/skills/config/MCP/jobs) |
| `HERMES_API_TOKEN` | Bearer, required if the gateway sets `API_SERVER_KEY` |
| `HERMES_HOME` | Hermes home dir (default `~/.hermes`) |
| `HERMES_AGENT_PATH` | Explicit path to a `hermes-agent` clone (else auto-detected) |
| `HERMES_PASSWORD` | Web-UI password; **required** when `HOST` ≠ loopback |
| `HOST` / `PORT` | Bind address (default `127.0.0.1`) / port (default `3000`) |
| `COOKIE_SECURE` | `0` for plain-HTTP LAN, `1` to force Secure behind a TLS proxy |
| `TRUST_PROXY` | Trust `x-forwarded-for` (only behind a sanitizing proxy) |
| `HERMES_WORKSPACE_AUTO_START_AGENT` | `false` to stop dev from auto-spawning the gateway |

Security model (mostly on by default; the env vars above are for opt-in remote
exposure):

- **Fail-closed startup guard** (`server-entry.js`): refuses to bind a
  non-loopback `HOST` unless `HERMES_PASSWORD` is set (bypass only via
  `HERMES_ALLOW_INSECURE_REMOTE=1`, not recommended).
- **Auth middleware** on API routes; session cookies `HttpOnly` +
  `SameSite=Strict` + `Secure` (prod).
- **CSP** via meta header in `src/routes/__root.tsx`; **path-traversal guards**
  on file/memory routes (real-path boundary checks); **rate limiting**;
  **SSRF guard** in `mcp-hub/lib/ssrf-guard.ts`.
- Never commit secrets. Report vulnerabilities per `SECURITY.md` (not public issues).

---

## 11. Swarm mode (runtime agent roster — distinct from this file)

The repo also hosts a **Swarm** control plane: persistent tmux-backed Hermes
workers with role-based dispatch. This is a **runtime/operations** concern, not
codebase-development guidance:

- **`swarm.yaml`** is the source of truth for the worker roster and routing.
- **`AGENTS.md`** documents the semantic worker roster (orchestrator, km-agent,
  builder, reviewer, qa, researcher, ops-watch, maintainer, strategist,
  inbox-triage) and the operating rules that keep `swarm.yaml`, profiles,
  skills, and wrappers aligned.
- **`agents/<worker>/`** holds per-worker profile docs; **`docs/swarm/`** has the
  architecture, roles, quickstart, and skills references.

If you change a worker, keep `swarm.yaml`, its profile `config.yaml`, its core
skill, and its wrapper **in sync** (per `AGENTS.md`). Do not confuse this
`CLAUDE.md` (how to develop the Workspace app) with `AGENTS.md` (how the swarm
workers are configured at runtime).

---

## 12. Deployment

- **Docker:** `docker compose up` pulls prebuilt images
  (`nousresearch/hermes-agent:latest` + `ghcr.io/outsourc-e/hermes-workspace:latest`);
  agent state persists in the legacy-named `claude-data` volume. Build from
  source with the `docker-compose.dev.yml` overlay. See `docs/docker.md`.
- **Service install:** `scripts/install-dashboard-service.sh` sets up
  launchd/systemd; see `docs/dashboard-service.md`.
- **Production server:** `server-entry.js` serves hashed assets with immutable
  caching, returns real 404s for missing `/assets/*` (never the SPA shell), and
  also listens on IPv6 loopback when bound to `127.0.0.1`.

---

## 13. Gotchas & rules to respect

1. **Don't rename `claude-*` / `CLAUDE_*` identifiers or asset files** without a
   coordinated migration — they are load-bearing for compat/cache (see §2).
2. **Don't hand-edit `src/routeTree.gen.ts`** and don't add it to the dev
   watcher's ignore list.
3. **Keep the server-only / client split:** `gateway-capabilities.ts` and
   `types/mcp-input.ts` must not reach the browser bundle.
4. **Don't add a blanket `process.env` define** in `vite.config.ts` — it breaks
   Docker runtime env vars.
5. **Prefer capability-gated graceful degradation** over hard errors; a missing
   backend endpoint should show a placeholder, not crash the surface.
6. **Prettier: no semicolons, single quotes, trailing commas** — run
   `pnpm check`.
7. **`pnpm build` must stay green**; run `npx tsc --noEmit` before pushing.
8. Files/dirs under `src/routes/` prefixed with `-` are non-routes (tests,
   helpers) — use that pattern rather than moving tests elsewhere.

---

## 14. Where to look

| Topic | Start here |
|---|---|
| Setup / pairing / troubleshooting | `README.md`, `docs/troubleshooting.md`, `docs/AGENT-PAIRING.md` |
| Full feature inventory | `FEATURES-INVENTORY.md` |
| Contribution rules | `CONTRIBUTING.md` |
| Naming rules | `docs/hermes-workspace-naming-contract.md` |
| Swarm architecture | `AGENTS.md`, `swarm.yaml`, `docs/swarm/` |
| MCP hub | `src/server/mcp-hub/`, `docs/` MCP specs |
| Docker | `docs/docker.md`, `docker-compose*.yml` |
| Windows setup | `AGENTS.md` (Windows notes), `docs/windows-setup-guide.md` |
| Security | `SECURITY.md`, `server-entry.js`, `src/routes/__root.tsx` |
