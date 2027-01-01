# Changelog

Package versions 1.2.1. Tests **60/60** on Blood 0.0.29
(clean tree, `BLOOD_NO_VERDICT_CACHE=1 blood test`).
Test scratch is gitignored and removed from the repo.

## Unreleased — hardening/qc-pass (honest-limit fixes)

- **CommonMark core + GFM markdown** in every mode (Blood-app,
  static, dynamic): ATX closing sequences and empty headings,
  spaced thematic breaks, tilde/longer fences, indented code,
  loose/tight and ordered-start lists, lazy blockquotes,
  reference titles on the next line, backslash escapes, entity
  references, multi-backtick code spans, `_` intraword rules,
  hard breaks, balanced link labels/destinations, escaped
  table pipes, footnote continuations, CRLF. Raw HTML stays
  escaped and URLs allowlisted (deliberate divergence).
- **MDX imports, exports and safe expressions**: imports alias
  registered/built-in components (no code is loaded),
  `export const` defines variables, `{expressions}` in text,
  children and props evaluate literals/variables/arithmetic/
  logic/ternary/template literals; function calls and unknown
  identifiers are rejected, never executed. Frontmatter fields
  are expression variables.
- **Persistent sessions**: Blood-app opt-in
  `app.with_session_file(path)` and dynamic-mode default
  (`.astro-cache/dynamic-sessions.tsv`, `persist_sessions` /
  `session_file` config). Only SHA-256 token hashes are stored,
  decoding is strict fail-closed, writes are atomic, and a new
  login rotates the token and destroys the previous session.

- **public/ symlink escape closed**: static serving, `/_image`,
  prerender copy/variant reads resolve root + candidate and
  require a regular file under the resolved root; dynamic
  serving does the same; static/dynamic file scans never follow
  symlinks into `dist/`.
- **Proxy-DNS SSRF closed**: DNS answers are all-or-nothing
  (every address must be global unicast), and proxied HTTPS
  CONNECTs to the locally validated IP literal instead of
  handing the hostname to the proxy to resolve.
- **`/_image` variant cache**: content-keyed, bounded
  (128 entries, 4 MiB/variant, 32 MiB/worker), width/quality
  validated before the decoder; changed sources miss.
- **Truncated BMP rejected**: structural completeness check in
  Blood and mirrored in the C shim; missing pixel rows are
  415/.None, never stb zero-fill.

## v1.2.1 — Blood 0.0.29

- Upgraded workspace toolchain pin 0.0.28 → 0.0.29
  (`blood rewrite --to 0.0.29 --from 0.0.28`), refreshed
  `package.lock` (`blood pkg update`; tls pins now
  `refs/tags/v0.0.29`), and bumped all package versions
  1.2.0 → 1.2.1. CLI scaffold now pins Blood 0.0.29 and
  fetches `astro` from the v1.2.1 tag. No code changes
  beyond pins/docs; 60/60 tests pass on Blood 0.0.29.

## Markdown XSS hardening (in v1.2.0)

- **Markdown URLs allowlisted in every mode** (Blood-app,
  static, dynamic): only `http`/`https`/`mailto`/`tel` schemes,
  schemeless URLs and `data:` raster images pass; everything
  else becomes `#`, after stripping the tab/CR/LF and leading
  control bytes browsers remove before scheme parsing, so
  obfuscated `javascript:` and scriptable `data:` URLs (HTML,
  SVG) cannot slip through. Angle-bracket destinations
  containing `)` are parsed whole so they reach the allowlist.
- **Static/dynamic markdown no longer passes raw HTML blocks
  through** — raw HTML is escaped like Blood-app markdown;
  authored markup belongs in an `.html` template. `esc_html`
  also escapes single quotes, and dynamic `{{server:name}}` /
  `{{island:name}}` only render plain island names, so a name
  cannot break out of the loader's JS string or URL path.
- Tests: two new XSS payload tests (raw HTML/event handlers,
  scheme obfuscation, attribute breakouts, MDX, island names,
  allowlisted URLs still working).

## v1.2.0 — dynamic config mode: Hugo-class cold build with sessions/actions/API

- **`mode=dynamic`** (`cli/dynamic.blood`, `astro-blood new
  <name> --dynamic`, `astro-blood serve`, `bench-dynamic/`):
  the prebuilt CLI binary is the server template and
  interprets `site.dynamic` (api/action/guard directives) +
  `src/pages` templates — building/serving compiles no site
  code. Sessions (httpOnly CSPRNG cookie, TTL, argon2id
  login, guards), actions (form PRG + JSON 422, append
  stores persisted to TSV, login/logout/session kinds), API
  routes (json/session/store/echo, 405 + Allow), counter +
  client + server islands, `#if`/`#each` templates,
  prerender/SSR per page. Declarative subset only — no
  custom handlers/middleware/DB/i18n/MDX/image service;
  Blood-app mode is unchanged for those.
- **Clean-machine cold build on instabox** (fresh HOME +
  fresh copy, no Blood on PATH, median of 7, two rounds):
  dynamic **0.0012-0.0014 s** vs Hugo 0.022 s, dist
  byte-identical 382 B to the static/Blood-app bench, all
  19 dynamic feature checks green after the timed builds.
  CLI binary 495 KB -> 951 KB (the runtime). See
  BENCHMARK.md dynamic-mode round.
- `minify_static` no longer traps on multibyte text.
- Tests 55/55 -> **58/58**.

## Prebuilt release: CLI binary + primed cache tarball (in v1.2.0)

- **`scripts/release.sh [version]`** builds the release
  package into `dist-release/`: prebuilt `astro-blood` +
  `astro-blood-dev` native binaries, the primed Blood store +
  object cache (CLI/dev/bench/example units + pkgs mirror),
  `install.sh`, `INSTALL.md`, `VERSION`, internal and external
  SHA-256 checksums, as `.tar.gz` + `.zip` (linux-x86_64:
  84 MB each, primed tree 115 MB unpacked).
  `scripts/install.sh` installs binaries to `~/.local/bin`
  and the primed cache to `~/.cache/astro-blood/primed`
  (permissions hardened for Blood's store checks).
- **The prebuilt CLI is self-sufficient**: it auto-detects
  the installed primed cache (env overrides still win, passes
  `BLOOD_PKG_CACHE` at the primed pkgs mirror so dynamic
  builds need no network for the tls lock deps), `astro-blood
  dev` forwards to the bundled `astro-blood-dev` on PATH, and
  a failed `build`/`check` exits nonzero (libc `exit`, new
  FFI symbol).
- **Clean-machine cold build, measured from the tarball on
  instabox** (fresh HOME + install + fresh copy, median):
  static **0.001 s** with no Blood installed — beats Hugo's
  0.022 s; dynamic 3.844 s with the shipped primed cache,
  1.168 s with `ASTRO_BUILD_DEV=1`, 8.284 s unprimed. The
  shipped object cache only partly transfers across machines
  (Blood keys objects by compiler/host identity); the
  same-machine primed figure from the round below (~1.27 s)
  does not carry over. See BENCHMARK.md release round.
- Tests 54/54 -> **55/55** (primed path/precedence).

## Cold-build round: static template mode, slim CLI, primed cache (in v1.2.0)

- **Static template mode** (`mode=static` in
  `astro-blood.config`, `astro-blood new <name> --static`):
  Hugo-style `.html`/`.md` pages + layout + frontmatter
  rendered by the CLI binary itself — building compiles no
  site code. Placeholders `{{content}}`/`{{title}}`/frontmatter
  keys/`{{counter}}`, markdown subset, minification, adapter
  files (404/`_headers`/sitemap/robots/RSS), public-dir copy,
  write-if-changed incremental, dev rebuild-on-change.
  `bench-static/` is the byte-identical equivalent of the
  bench site: warm build **0.002 s** (Hugo 0.022 s).
- **CLI cold-compile slimming**: child commands via libc
  `system()` with shell-quoted arguments instead of
  `std.sys.spawn_io` (~1,100 compiler units); dev watcher
  split into `astro_cli.dev.main` (wrapper builds
  `.astro-cache/astro-blood-dev` on demand; `blood run
  astro_cli.main -- dev` now prints where dev went); preview
  uses `std.os.recv`. CLI 2,277 -> 1,162 units, 686 -> 476 KB.
- **Framework**: server `std.os.recv` instead of
  `std.sys.Net.recv` (serve no longer needs `std.sys.Net`);
  FNV-1a instead of blake3 for ETags, incremental manifest,
  image-variant names and `content_hash` (now 16 hex chars;
  opaque change tokens, not security boundaries — password
  hashing still argon2id). Bench binary 994 -> 896 KB.
- **Shared/primed Blood cache**: `ASTRO_BLOOD_DB` +
  `ASTRO_BLOOD_CACHE` for one store + object cache across
  CLI/site/dev compiles; `scripts/prime-cache.sh` primes both
  into `~/.cache/astro-blood/primed` for release packaging
  (wrapper auto-uses it; object cache must live outside the
  checkout). Cold totals on instabox: dynamic 12.9 s -> 1.27 s
  primed, static 5.6 s -> 0.24 s primed, 0.002 s with a shipped
  CLI binary. Wrapper pre-compiles the site binary in parallel
  with a stale CLI (`ASTRO_NO_PARALLEL=1` opts out);
  `ASTRO_BUILD_DEV=1` compiles the site binary unoptimised.
  Build stamp accepts a binary at least as new as every source
  (make-style) in addition to the content stamp.
- Tests 51/51 -> **54/54**. See BENCHMARK.md cold-build round
  for before/after numbers and the structural cold-compile
  bound vs Hugo's prebuilt binary.

## Page cache, inline islands, build cache, connection-drop fix (in v1.2.0)

- **Build/dist tuning round** (final six-framework benchmark,
  instabox `render`): build 0.22 s -> **0.003 s** warm median
  via the CLI compile cache (forced recompile 0.034 s, raw
  `blood build` + prerender 0.041 s, first-ever build 9.6 s;
  Hugo 0.022 s remains fastest uncached), dist 1,309 B ->
  **382 B** (Eleventy 387 B, Hugo 436 B). Serving: astro-blood
  76,917 rps on `/`, Hugo took `/about` (71,054 vs 61,900,
  overlapping variance). See BENCHMARK.md.
- **HTML minification on by default** (Astro `compressHTML`):
  `astro.minify_html`, applied to prerendered pages/404 and
  page-cache entries; `app.with_compress_html(false)` opts
  out. `<pre>`/`<textarea>` verbatim, inline spacing kept.
- **Adapter files optional**: `app.with_adapter_files(false)`
  or per-file `app.emit_rss = false` etc. (config keys
  `adapter_files` / `emit_*`); unemitted files are not
  generated. Live `/rss.xml` + `/sitemap.xml` routes unchanged.
- **Incremental manifest moved out of dist/** into a sibling
  `.astro-cache/`; `app.incremental = false` disables it.
  Legacy in-dist manifests are read once for migration, never
  rewritten (delete the stale file manually).
- **CLI overhead**: cached native CLI binary in the wrapper,
  per-entry compile-cache binary/stamp (sites no longer
  clobber each other), per-file hash cache keyed by
  mtime+len (stat instead of read+hash; `ASTRO_FORCE_BUILD=1`
  rehashes), unreferenced sibling packages skipped,
  `codegen=false` for manual routing, build switches in
  `astro-blood.config` passed as `ASTRO_*` env
  (`app.apply_build_env()`), prerender log batched
  (`prerender_log=false` for summary only), image/loader
  scans skipped when unreferenced.

- **Six-framework benchmark** (Astro/Next/Nuxt/Hugo/Eleventy,
  equivalent sites, clean instabox machine): astro-blood leads
  serving (71,370 rps on `/`), cold start, RSS, and page weight;
  Hugo builds faster, Hugo/Eleventy dists are smaller. See
  BENCHMARK.md; harness in `bench/run_bench.py`, sites in
  `bench-sites/`.
- **Auto page cache**: pages declared `prerender` are cached in
  memory per worker without an explicit `app.cache_page` call.
  Gzip variants are precompressed once on cache entry; static
  files are memory-cached with ETag/304 after one disk read.
- **Keep-alive loop**: iterative instead of recursive, cap
  10,000 -> 100,000 requests (the old cap dropped 32 connections
  per run above ~50k rps; now 0 errors at 71k rps).
- **Prerender output**: loader files written only when a page
  references them; manifest hashes shortened to 16 hex chars.

- **Page cache**: `app.cache_page(pattern)` renders a static page
  once per worker and serves it from memory with ETag/304 and a
  precompressed gzip variant; session/query requests render fresh,
  guarded routes are never cached. Static files and `/_astro/*.js`
  loaders get the same ETag/gzip treatment. Example static pages
  are cache-marked (guestbook/login/account/admin/now are not).
- **Inline islands**: `astro.inline_island` / `astro.counter_island`
  ship a self-contained widget with no generic loader (counter:
  56 B of JS). Loaders trimmed further; example home JS 1,715 B.
- **Benchmark**: equivalent-site head-to-head vs Astro 7.5.5 in
  `bench/` — astro-blood ahead on throughput, latency, HTML/JS
  weight, build, cold start, and RSS; see BENCHMARK.md.

- **Build**: CLI content-hashes sources and skips the native compile
  when unchanged (repeat build 13.4 s -> 0.23 s; forced full build
  2.0 s; `ASTRO_FORCE_BUILD=1` bypasses). Codegen writes
  routes.gen.blood only on change.
- **Shipped JS**: loaders minified and combined into one inline
  per-page runtime (`astro.runtime_scripts`, only what the page
  uses); example home JS ~12 KB / 4 scripts -> 1,862 B / 2 tags.
- **Connection drops fixed**: keep-alive cap 100 -> 10,000 with an
  honest `connection: close` on the final response (the old cap
  closed sockets clients were told to reuse: ~1% drops at
  saturation), listen backlog 1024, worker queue 1024 with
  backpressure instead of refusal. 0 drops re-measured.

## v1.1.0 — split FFI packages, proxy HTTPS, worker pool, secure sessions, markdown/MDX/image

- **FFI split**: core `astro` has no native code and no TLS dep.
  SQLite moved to optional `astro-db` (`astro_db`), stb image to
  `astro-image` (`astro_image`), remote/TLS content to
  `astro-remote` (`astro_remote`); core exposes `DbHook`/`ImageHook`
  service interfaces with `*.None` defaults (`/_image` answers 501
  until astro-image is installed). Scaffold `new` fetches only core
  `astro` from the v1.1.0 tag — verified against a local git tag
  with no `sqlite3.c` in the tree: scaffold builds and serves
  (home/blog 200). Example uses all three optional packages.
- **HTTPS through proxy**: `astro_remote.https_get` honours
  `HTTPS_PROXY`/`https_proxy` (HTTP CONNECT, Basic auth from
  userinfo, `NO_PROXY` bypass, fail-closed). Verified live against
  public internet: raw.githubusercontent.com remote.json fetched
  over CONNECT+TLS (689 bytes, schema-validated).
- **Markdown/MDX/image**: setext headings, reference-style links,
  autolinks + bare URLs; `app.register_component` generic MDX
  components (props/children, nested, unknown escaped); static
  adapter pre-generates real image variants into `dist/_image/`
  via the ImageHook (the manifest records each variant's outcome).
  WebP: stb_image has no WebP codec, so no WebP decode/encode.
- Tests 46/46. Package versions 1.1.0.

## Worker pool + secure sessions (in v1.1.0)

- **Worker pool replaces the sequential server**: `astro.serve(astro.ServeConfig { port, workers })`
  (example `WORKERS` env, default 8). Each worker builds its own
  App through the new shareable `astro.AppFactory` service (stored
  handler fns cannot cross threads — vena pattern); connections
  come from a shared queue. `App.serve(port)` is removed — provide
  an AppFactory layer + `std.tasks.PoolTasks` at the root (CLI
  scaffold updated; `.Scheduler` cap granted by the caller).
- **Shared state stays consistent**: sessions/state/db_rows
  snapshot/request counter live in one
  `Shared<Mutex<astro.SharedState>>`, seeded from the first built
  app. Workers snapshot in under the lock, run handlers unlocked,
  and merge the mediated Outcome diffs back under the lock —
  concurrent logins/appends never overwrite each other, DB inserts
  are serialized + busy-retried. A slow handler blocks only its
  worker (example `/api/slow`, ~1.6 s, while `/api/health` answers
  in ~2 ms; 8 parallel health checks max ~7 ms during it).
- **HTTP/1.1 keep-alive** with pipelined-leftover parsing
  (`astro.split_request`/`wants_close`), fair requeue so idle
  keep-alive connections never pin a worker, 100-request cap,
  one-write responses.
- **Secure sessions**: tokens are 32 bytes from the
  `std.sys.Random` CSPRNG, hex-encoded (was BLAKE3 of
  counter+time+username), fail-closed on CSPRNG error.
  `App.handle_request`/`handle_request_outcome` now need
  `std.sys.Random` — provide `std.sys.Host` at the root.
- **Password auth**: `astro.hash_password`/`verify_password`
  (argon2id, 19 MiB/t=2/p=1, constant-time compare). Example demo
  login is `demo` / `astro-blood`, stored only as salt+hash;
  wrong password/unknown user is rejected with no session cookie;
  login page gained a password field.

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
