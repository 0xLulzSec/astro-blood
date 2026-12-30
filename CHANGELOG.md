# Changelog

## v0.6.0 — prefetch, middleware, API routes, server islands

- Prefetch: `data-astro-prefetch="hover|viewport|load|false"` links
  warmed by `/_astro/prefetch.js` (same-origin, deduped, respects
  data-saver/2g); example nav uses viewport (guestbook hover).
  Script emitted only on pages containing a prefetch link.
- Middleware: `app.use(fn(mut ctx) -> Option<Response>)` chain
  before every route with short-circuit; `ctx.locals`
  (`set_local`/`local`) shared with pages/API/server islands;
  `header:<name>` locals become response headers. Example:
  request-id + `x-response-time-ms` on every response, `/admin`
  401 wall (also guarded so SSG/sitemap exclude it).
- API routes: `app.api(method, pattern, handler)` JSON endpoints,
  `ctx.body_field` JSON/form parsing (flat fields incl.
  number/bool), 405 + `Allow` on wrong method. Example
  `/api/health`, `/api/posts`, `/api/guestbook` GET/POST persisted
  in SQLite. Fixed a UTF-8 trap in JSON escaping (em dash).
- Server islands (`server:defer`): fallback placeholder in the
  page, fragment from `/_server-island/<name>` rendered with full
  Context; example stats widget (server time + guestbook count).
  Static adapter prerenders the fallback only.
- Tests 28/28 (middleware locals/short-circuit, API 405/body,
  server island fragment, prefetch modes, example phase-6 flow).

## v0.5.0 — full markdown, Astro DB, env schema

- Markdown GFM: tables with alignment, task lists, strikethrough,
  nested lists/blockquotes, heading anchor ids + links, footnotes,
  ordered lists, images, `javascript:` URL blocking, fenced code
  with server-side syntax highlighting (keyword/string/comment/
  number `tok-*` spans). Example post `markdown-full.md` uses all
  of it; CSS classes in the example stylesheet.
- Astro DB-like: real SQLite via vendored public-domain
  amalgamation (fetch script + pinned SHA-256, `sqlite3.c` not
  committed), schema builder, idempotent migrations, bound-
  parameter query builder. Framework-mediated access for stored
  handlers: `result.db_insert` writes, `ctx.db_table_rows` reads.
  Example guestbook now persists across restarts (verified live).
- Env schema: typed string/int/bool/url vars, required + defaults,
  startup validation reporting all problems at once, typed
  `astro.env`/`env_int`/`env_bool` access. Example declares
  PORT/SITE_URL/ASTRO_DEV/PRERENDER/DIST_DIR/DB_PATH and refuses
  to serve on invalid env.
- Tests 23/23 (markdown GFM, DB CRUD/injection/persistence, env
  validation, guestbook persistence across app instances).

## v0.4.0 — dev toolbar, image service, RSS

- Dev toolbar: `ASTRO_DEV=1` (scripts/dev.sh) injects a bottom bar
  into HTML responses — route, locale, render time, island count,
  sitemap/RSS links. Prerender and production never contain it.
- Image service: vendored stb (public domain) compiled into the
  binary; `GET /_image?src=/hero.png&w=320&fmt=png|jpeg|bmp&q=82`
  really resizes/transcodes files under `public/` with immutable
  cache headers and traversal guard. `astro.image` srcset points
  at the endpoint; SVG passes through. Binary responses supported.
- RSS: `/rss.xml` from the content collection (newest first,
  title/link/description/RFC 822 pubDate), alternate link in the
  layout head, static adapter writes `rss.xml`; `/sitemap.xml` is
  also served live.

## v0.3.0 — i18n, actions, sessions

- i18n routing: `app.with_i18n(["en", "id"], "en")`, default locale
  unprefixed, others prefixed (`/id/about`); `astro.t(ctx, key)`
  with default-locale fallback, hreflang alternate + x-default
  head links, language switcher in the example layout, SSG
  prerenders both locales (20 pages) and sitemap lists them.
- Actions: `app.action(name, handler)` at `POST /_actions/<name>`;
  HTML forms work without JS (PRG 303, `?ok=1`/`?error=…`), fetch
  JSON returns structured `{ok, message, errors}` (422 on invalid);
  `/_astro/actions.js` enhances `data-action-form` forms. Example
  guestbook with validation and entry list.
- Sessions: `astro_session` cookie (httpOnly, SameSite=Lax, TTL),
  in-memory store with expiry purge, `ctx.session_get`, route
  guards (`app.guard`), demo login (any username) + protected
  `/account` + logout. Guarded routes are excluded from SSG.
- Dev server parses method/headers/body and emits response headers
  (redirects, Set-Cookie); `.Clock` capability added.

## v0.2.0 — codegen, MDX, adapters

- `astro-gen` CLI: scans `src/pages/**/*.blood`, generates
  `routes.gen.blood`; add a page file, rerun gen, route appears
  (example gained `/now` this way).
- MDX-like content: `.mdx` entries with embedded components
  (`<Counter />` island, `<Callout>`, `<Badge>`), frontmatter still
  schema-validated, unknown components escaped.
- Deploy adapters: static dist/ now ships `404.html`, `_headers`,
  `sitemap.xml`, `robots.txt`; server templates (systemd + nginx)
  and `docs/DEPLOY.md`.

## v0.1.0 — initial

- File-based routing, zero-JS SSR, islands
  (client:load/visible/idle), content collections with schema
  validation, components, SSG prerender, image srcset markup,
  view transitions, dev server.
