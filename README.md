# astro-blood

**Astro, rewritten in pure [Blood](https://blood-lang.org).**

The Astro model — zero-JS pages by default, islands architecture,
file-based routing, content collections, static generation — rebuilt
as a native Blood framework that compiles to **one binary** with no
Node.js, no npm, and no runtime dependencies.

> Status: v1.1.0, built and tested on
> Blood 0.0.28. This is an independent reimplementation of Astro's
> *concepts*; it is not affiliated with or endorsed by the Astro
> project.

## Why

Astro's core idea is excellent: ship HTML, hydrate only the
interactive islands. astro-blood keeps that model and drops the
JavaScript toolchain underneath it. Pages, layouts, components,
routing, markdown, and the dev server are all Blood; the only
JavaScript in the system is the small island loader and whatever
island components you write.

## Features

| Astro concept | astro-blood |
| --- | --- |
| File-based routing `src/pages/**` | Drop a file in `src/pages/`, run `astro-gen`, route appears — codegen scans the tree and generates `routes.gen.blood` (including `[slug]` and `[...rest]`) |
| Zero-JS by default | Pages are server-rendered HTML. Island scripts are emitted **only** on pages containing an island; other pages ship no island JS (opt-in prefetch/server-island scripts only where used) |
| Islands + `client:load` / `client:visible` / `client:idle` | `astro.island_load` / `island_visible` / `island_idle`, hydrated by a tiny loader (`/_astro/islands.js`) using IntersectionObserver / requestIdleCallback |
| Content collections | Markdown **and MDX-like** files with frontmatter, validated against a schema (required fields, booleans, `YYYY-MM-DD` dates) at load time; invalid entries are reported and excluded. `.mdx` embeds components: `<Counter start="5" />` island, `<Callout type="warn">…</Callout>`, `<Badge>` |
| `.astro` components, props, slots | Components are plain Blood functions returning `astro.Html`; props are parameters, the default slot is an `Html` parameter, named slots are extra parameters. Text is escaped by default |
| Static generation (SSG) | `app.prerender("dist")` writes every static route plus one page per collection entry, copies `public/`, emits the island loader |
| Deploy adapters | Static: dist/ ships `404.html`, `_headers`, `sitemap.xml`, `robots.txt` for Cloudflare Pages/Netlify/GitHub Pages. Server: same binary under systemd + nginx (templates in `deploy/`, guide `docs/DEPLOY.md`) |
| `<Image>` component + image service | `astro.image(src, alt, widths)` emits `srcset` to `/_image?src=&w=&fmt=` — a real resize/transcode endpoint (vendored stb, compiled into the binary) with immutable cache headers; SVG passes through |
| View transitions | `astro.view_transitions_head()` — native same-origin transitions, no JavaScript |
| i18n routing | `app.with_i18n(["en", "id"], "en")` — default locale unprefixed (`/about`), others prefixed (`/id/about`); `astro.t(ctx, key)` dictionaries with fallback, `astro.hreflang_head(ctx)` alternate + x-default links, SSG prerenders every locale |
| Actions | `app.action("guestbook", handler)` at `POST /_actions/<name>` — plain HTML form works without JS (PRG redirect, `?ok=1` / `?error=…`), fetch JSON gets structured `{ok, message, errors}` with 422 on validation failure; `/_astro/actions.js` progressively enhances `data-action-form` forms |
| Sessions | Cookie session (`astro_session`, httpOnly, SameSite=Lax, TTL), in-memory store shared across workers, `ctx.session_get(key)`; actions set/clear sessions, `app.guard("/account", check)` redirects when logged out. Tokens are 32 bytes from the `std.sys.Random` CSPRNG (hex); `astro.hash_password`/`verify_password` are argon2id (19 MiB, t=2) — example demo login is `demo` / `astro-blood`, stored only as salt+hash |
| Server + toolbar | Concurrent worker-pool HTTP/1.1 server in Blood (keep-alive, pipelining; each worker builds its own App via the `astro.AppFactory` service, sessions/state/db snapshot shared via `Shared<Mutex<SharedState>>` with outcome-diff merge, so a slow handler blocks only its worker — try `/api/slow` vs `/api/health`), static files from `public/`; `WORKERS` env sets pool size (default 8). With `ASTRO_DEV=1` a dev toolbar shows route, locale, render ms, island count, sitemap/RSS links — never in prerender/production |
| RSS | `/rss.xml` from the content collection (newest first, RFC 822 pubDate), alternate link in head, written by the static adapter |
| Markdown (GFM) | Tables with alignment, task lists, strikethrough, nested lists/quotes, heading anchor ids + links, footnotes, fenced code with server-side syntax highlighting (`tok-*` CSS classes) |
| Astro DB-like | Real SQLite (vendored amalgamation compiled in): schema builder, migrations, bound-parameter query builder (`where_eq`/`where_op`/`order`/`limit`); actions write via `result.db_insert`, pages read `ctx.db_table_rows("guestbook")` — the example guestbook persists across restarts |
| Env schema | `astro.EnvSchema` typed vars (string/int/bool/url), required + defaults, validated at startup with fail-fast errors; typed access `astro.env(ctx, "SITE_URL")` / `env_int` / `env_bool` |
| Prefetch | `<a data-astro-prefetch="viewport">` (or `hover` / `load` / `false`) warms the next page via `/_astro/prefetch.js` — same-origin only, each URL once, respects data-saver and 2g; script emitted only on pages with a prefetch link |
| Middleware | `app.use(fn(mut ctx) -> Option<Response>)` chain before every route; `.Some(response)` short-circuits, `ctx.set_local` / `ctx.local` shares data with pages/API/islands, `header:<name>` locals become response headers. Example: request-id + `x-response-time-ms`, `/admin` 401 wall |
| API routes | `app.api("GET", "/api/posts", handler)` JSON endpoints beside pages; `ctx.body_field` parses JSON/form bodies, wrong method is 405 + `Allow`. Example: `/api/health`, `/api/slow` (deliberately slow, proves the pool), `/api/posts`, `/api/guestbook` (GET/POST, SQLite-backed) |
| Content layer (remote) | `astro.load_remote_collection(source, schema, ".astro-cache", ttl, now)` — JSON array (or `{"data": [...]}`) from a local file, `http://` URL, or `https://` URL (TLS 1.3 via Blood's `tls.awslc`, system roots, SNI + certificate verification; `astro.https_get_with_ca` for a private CA), same schema validation, disk cache with TTL + stale-cache fallback; `body`/`content` becomes markdown. Example `/remote` page; `REMOTE_CONTENT` env overrides the source |
| Hybrid rendering | Per-page render mode like Astro `export const prerender`: marker comment `// astro: prerender = false` in a page file (codegen emits `page_file_mode(..., "ssr")`) or `app.page_mode(pattern, page, "ssr" \| "prerender")`; `app.with_output("hybrid" \| "server" \| "static")` sets the default. SSR pages are excluded from `dist/` and the sitemap and render per request; prerender pages stay static even under `output: server`. Example: `/now` is SSR-only, `/changelog` always prerendered |
| CLI | `astro-blood new/dev/build/preview/check/gen` (`blood run astro_cli.main -- <cmd>`): scaffold starter that fetches the `astro` package standalone from `github:0xLulzSec/astro-blood@v1.1.0` (`--path astro`, caps + `allow_ffi` + transitive TLS grants wired; `ASTRO_BLOOD_PATH` overrides with a local path for framework dev), dev server with watch-restart + codegen, incremental build, static preview server, route/content/env validation. Per-project `astro-blood.config` |
| Incremental prerender | Content-hash manifest (`dist/.astro-manifest`, blake3 per output): unchanged pages/assets are skipped, report shows written/skipped |
| Server islands | `server:defer`: `app.server_island("stats", render)` + `astro.server_island("stats", fallback)` — page ships with fallback, fragment loads from `/_server-island/stats` with full Context (session, locals, DB rows, now) |

## Quick start

Requires Blood 0.0.28 (`blood --version`).

```sh
# one-time: fetch the SQLite amalgamation (public domain, checksum-pinned)
scripts/fetch-sqlite.sh

# run the example blog (dev server on http://localhost:4321)
scripts/dev.sh
# or: blood run example.main

# static build into dist/ (+ native server binary)
scripts/build.sh
# or: PRERENDER=1 blood run example.main

# tests
blood test
```

## Example site

`example/` is a small blog proving the whole feature set:

- `example/pages.blood` — home (three islands: load/visible/idle,
  image component, latest posts), about (zero JavaScript), blog
  index, blog post page
- `example/layouts.blood` — root layout; island scripts only when
  the page contains an island
- `example/components.blood` — `card` (props + slot), `badge`,
  `post_card`
- `example/src/content/blog/*.md` — content collection with
  schema-validated frontmatter (drafts filtered out)
- `example/public/` — `style.css`, `counter.js` (island
  components), `hero.svg`
- `example/main.blood` — wires routes by `src/pages/**` file path,
  loads the collection, serves or prerenders

Verified behavior: home/blog/post/island-loader/static assets all
serve 200; the about page contains zero `<script>` tags; `/id` and
`/id/about` render Indonesian with hreflang links; the guestbook
action validates (422 JSON), accepts form posts (303 PRG), and lists
entries; `/account` redirects to `/login` until the demo login
(`demo` / `astro-blood`, argon2id-verified; wrong password is 422
with no cookie) sets a session cookie, logout clears it; SSG writes 20 pages (both
locales, guarded routes excluded) plus assets to `dist/`;
`blood test` passes 19/19.

## Writing a page

```blood
namespace example

pub fn home_page(ctx: astro.Context) -> str {
    let counter: astro.Html = astro.island_load("counter", "{\"start\": 3}",
        astro.html_raw("<button type=\"button\">Count: 3</button>"))
    "<h1>Hello</h1>${counter.render()}"
}
```

Register it by file path — the route is derived, Astro style:

```blood
app.page_file("src/pages/index.blood", home_page)          // /
app.page_file("src/pages/blog/[slug].blood", post_page)   // /blog/{slug}
```

Island components are small vanilla-JS factories:

```js
AstroBlood.register("counter", (el, props) => {
  let count = props.start || 0;
  const btn = el.querySelector("button");
  btn.addEventListener("click", () => { count += 1; btn.textContent = "Count: " + count; });
});
```

## Content collections

```blood
let schema = astro.Schema {
    required: ["title", "description", "date"],
    booleans: ["draft"],
    dates: ["date"],
}
let loaded = astro.load_collection("example/src/content/blog", schema)
// loaded.0: valid entries, loaded.1: validation errors
```

Markdown is GFM-flavoured: headings with anchor ids, paragraphs,
bold/italic/strikethrough, inline code, links/images, ordered,
unordered, nested and task lists, nested blockquotes, GFM tables
with alignment, footnotes, horizontal rules, and fenced code with
server-side syntax highlighting (keywords/strings/comments/numbers
as `tok-*` spans). Input is escaped before markup generation, so
raw HTML in markdown never passes through, and `javascript:` URLs
are blocked.

## Astro DB + env schema

```blood
let table = astro.Table.new("guestbook")
table.id(); table.text("name"); table.text("message"); table.timestamps()
app.with_db("example.db", [table])   // migrated on serve

// in an action handler (stored fn, no service needed):
result.db_insert.push(("guestbook", [("name", .Text(name))]))
// in a page:
for row in ctx.db_table_rows("guestbook") { row.text("name") }
```

Direct driver use (`provide { astro.Sqlite }`): `astro.db_open`,
`db_migrate`, `db_insert`, `db_select` with `astro.Query`,
`db_find`, `db_delete`, `db_count` — bound parameters everywhere.

```blood
let schema = astro.EnvSchema.new()
schema.int("PORT", "4321")
schema.url("SITE_URL", "https://example.com")
schema.bool("ASTRO_DEV", "false")
schema.required_string("API_KEY")
let loaded = astro.load_env(schema)  // (values, errors); fail fast on errors
app.with_env(loaded.0)               // astro.env(ctx, "SITE_URL")
```

## Honest limits vs. real Astro

- **Not `.astro` syntax compatible.** Components and pages are Blood
  functions, not `.astro` files with a frontmatter script block.
- **No React/Vue/Svelte/Solid components.** An island is a vanilla-JS
  factory registered with the loader. There is no JSX, no framework
  renderer, and no npm ecosystem.
- **Codegen is a manual step outside dev.** `astro-blood dev` watches
  and regenerates; `gen`/`build`/`check` also regenerate or verify.
  Page files must follow the namespace convention in `cli/main.blood`.
- **Remote content is flat JSON objects only**, fetched at
  startup/build — not per request. Cache TTL is whole-collection.
  https:// uses Blood's pre-alpha/unaudited TLS stack (`tls.awslc`);
  IPv4 only after DNS resolution, no client certificates, no
  redirects. The root must provide `tls.awslc.Sys`/`tls.awslc.Live`
  and carry a direct `tls.awslc` dep.
- **Standalone scaffold**: `new` fetches only core `astro` (no native code) from the v1.1.0 tag; DB/image/remote are optional packages (`astro-db`, `astro-image`, `astro-remote`). Verified with a local git tag without `sqlite3.c`: scaffold builds and serves.
- **Markdown is GFM-flavoured, not full CommonMark**: setext headings, reference links and autolinks supported; no raw HTML blocks; syntax
  highlighting is a small tokenizer (keywords/strings/comments/
  numbers), not a grammar. MDX built-ins (Counter, Callout, Badge) plus user components via `app.register_component`; no imports or expressions.
- **DB is SQLite only** (no remote/libSQL Astro DB), one file, and
  the framework opens it per request to load rows / apply action
  inserts (writes serialized across workers, busy-retried) — not a
  connection pool. SSG pages render without DB rows. `sqlite3.c`
  (8.9 MB) is fetched by `scripts/fetch-sqlite.sh`, not committed.
- **Env fail-fast prints errors and refuses to serve**, but the
  process still exits 0 (no exit-code API used yet); check stderr.
- **Image service**: `/_image` resizes/transcodes PNG/JPEG/BMP
  (stb, astro-image package) at request time, and the static
  adapter pre-generates variants into `dist/_image/` with a
  manifest. No WebP/AVIF (stb has no WebP codec), no EXIF.
- **Server is a worker pool, still single-process**: HTTP/1.1
  keep-alive with fair requeue (idle keep-alive never pins a
  worker), 100 requests per connection. No HTTP/2, no TLS
  termination (put nginx/Caddy in front — see `deploy/`).
- **Adapters are static + plain VPS only** (no Cloudflare Workers/
  Vercel/Netlify Functions SSR adapter, no Tailwind integration).
- **Sessions/actions state is in-memory, single process**, shared
  across the worker pool (`Shared<Mutex<SharedState>>`, TTL expiry)
  but reset on restart and absent in SSG — guarded/action pages
  need the server adapter. Session tokens are 32 CSPRNG bytes
  (`std.sys.Random`, hex; fail-closed if the CSPRNG fails); demo
  login is `demo` / `astro-blood` verified against a stored
  argon2id hash. Blood's crypto is pre-alpha/unaudited upstream.
- **i18n is routing + dictionaries only**: no locale content
  collections, pluralization, or Accept-Language negotiation.
- **Middleware is before-only**: it can short-circuit and set
  locals/headers, but cannot rewrite the response body after the
  route runs. Timing is measured by the dev server around the
  whole dispatch.
- **API routes return `ApiResult`**, not a bare `Response`, so the
  framework can apply session/state/DB mutations for stored
  handlers. JSON body parsing is flat string/number/bool fields.
- **Server islands need the server adapter** for the fragment
  endpoint; the static adapter prerenders only the fallback.
  Prefetch uses `<link rel=prefetch>` (no Speculation Rules).
- Blood itself is pre-alpha; expect upstream breaking changes.

## Project layout

```
astro/            framework package (namespace astro)
  lib.blood       routing, components, islands, collections,
                  markdown/MDX, SSG, adapters, dev server,
                  image service, RSS, dev toolbar
  db.blood        SQLite driver, schema/query builder, migrations
  env.blood       env schema validation + typed access
  vendor/         stb image headers + sqlite3.h (public domain);
                  sqlite3.c fetched, not committed
  lib_tests.blood
cli/              astro-gen codegen (namespace astro_cli)
example/          example blog (namespace example)
  main.blood      wiring: collection load, register_pages, serve/prerender
  routes.gen.blood  generated page registration (astro-gen)
  pages.blood     home / about / blog / guestbook / login / account
  src/pages/**    page files discovered by astro-gen
  layouts.blood   root layout
  components.blood
  src/content/blog/*.md, *.mdx
  public/         style.css, counter.js, hero.png, hero.svg
deploy/           systemd unit + nginx snippet (server adapter)
docs/DEPLOY.md    static + server deploy guide
scripts/          dev.sh, build.sh, gen.sh, fetch-sqlite.sh, gen-hero.py
```

## Contributing

Issues and pull requests welcome. Design rules: zero JS unless an
island asks for it, escape by default, and every feature claim in
this README must be backed by a test or a live check.

## License

MIT. Astro is a trademark of its respective owners; this project is
an independent reimplementation of its concepts in Blood.
