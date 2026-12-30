# Changelog

## v1.0.0 — HTTPS remote content, standalone scaffold, hybrid rendering

- HTTPS remote content: `astro.https_get` / `https_get_with_ca`
  TLS 1.3 client over Blood's official `tls`/`tls.io`/`tls.awslc`
  packages (system trust roots, SNI, certificate verification;
  private-CA variant for local test servers).
  `load_remote_collection` now accepts `https://` sources; the
  example provides `tls.awslc.Sys`/`tls.awslc.Live` at the root and
  `REMOTE_CONTENT` may be an https URL. Verified against a local
  TLS server (fetch OK with the test CA, rejected by system roots);
  public-internet fetch could not be proven from the build VM
  (proxy-only egress, direct sockets blocked).
- Standalone scaffold: `astro-blood new` now writes a git-tagged
  dependency (`github:0xLulzSec/astro-blood@v1.0.0`, path `astro`)
  with correct caps, `allow_ffi`, a direct `tls.awslc` dep and
  transitive TLS grants in `workspace.blood`;
  `ASTRO_BLOOD_PATH` still overrides with a local path for
  framework development. Verified against a local git tag:
  fetch + lock + codegen work; build + serve work when
  `vendor/sqlite3.c` is present in the tagged tree (it is
  gitignored here — see README limits).
- Hybrid rendering: per-page `prerender`/`ssr` modes
  (`app.page_mode`, `app.page_file_mode`, `app.set_page_mode`,
  `app.with_output("hybrid"|"server"|"static")`), codegen reads
  `// astro: prerender = false|true` markers in page files.
  SSR pages are excluded from `dist/` and the sitemap; example
  `/now` is SSR-only (live server time), `/changelog` always
  prerendered.
- `package.lock` is now committed (official TLS deps pinned);
  package versions 1.0.0. Tests 34/34.

## v0.7.0 — content layer remote, full CLI, incremental prerender

- Content layer: `astro.load_remote_collection` loads a JSON
  collection (array or `{"data": [...]}`) from a local file or an
  `http://` URL (plain-socket HTTP/1.1 GET, chunked supported),
  validates against the same Schema, caches in `.astro-cache/`
  keyed by blake3(source) with TTL; stale cache is used with an
  error note when a refetch fails. Entries are kind `remote`,
  `body`/`content` renders as markdown. Example `/remote` page +
  `example/src/content/remote.json`; `REMOTE_CONTENT` env overrides.
  https:// fetch is not supported yet (no TLS client in package).
- CLI `astro-blood`: `new` (starter scaffold), `gen`, `dev`
  (codegen + watch-restart + dev toolbar), `build` (codegen +
  compile + incremental prerender), `preview` (static dist server),
  `check` (routes freshness, content frontmatter, env sanity),
  `help`. Per-project `astro-blood.config`; example config included.
  Verified end to end: new -> gen -> check -> build (13 written,
  then 0 written/13 skipped) -> preview -> dev.
- Incremental prerender: `app.prerender_report(dist)` returns
  written/skipped/pages; blake3 manifest `dist/.astro-manifest`
  skips unchanged pages, adapter files and public assets.
  Example: 40 written, then 0 written / 40 skipped.
- Tests 31/31 (remote parse/schema/cache TTL/stale, incremental
  skip, CLI config).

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
