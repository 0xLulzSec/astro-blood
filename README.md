<div align="center">

# astro-blood

**Astro, rewritten in pure [Blood](https://blood-lang.org).**

[![version](https://img.shields.io/badge/version-1.2.1-crimson)](https://github.com/0xLulzSec/astro-blood/releases/tag/v1.2.1)
[![Blood](https://img.shields.io/badge/Blood-0.0.29-black)](https://blood-lang.org)
[![tests](https://img.shields.io/badge/tests-60%2F60-brightgreen)](#testing)
[![license](https://img.shields.io/badge/license-MIT-blue)](LICENSE)
[![Sponsor](https://img.shields.io/badge/sponsor-0xLulzSec-ea4aaa)](https://github.com/sponsors/0xLulzSec)

Zero-JS pages by default · islands architecture · file-based routing ·
content collections · SSG + SSR + hybrid · **one native binary** —
no Node.js, no npm, no runtime dependencies.

</div>

> **Status: v1.2.1**, built and tested on Blood 0.0.29 (60/60 tests).
> This is an independent reimplementation of Astro's *concepts* in
> Blood; it is not affiliated with or endorsed by the Astro project.
> Every feature claim below is backed by a test or a live check;
> known limits are listed honestly in
> [Honest limits](#honest-limits-vs-real-astro).

## Why

Astro's core idea is excellent: ship HTML, hydrate only the
interactive islands. astro-blood keeps that model and drops the
JavaScript toolchain underneath it. Pages, layouts, components,
routing, markdown, content collections, the image service, the
SQLite layer, and the concurrent dev/production server are all
Blood, compiled to a single native binary. The only JavaScript in
the system is a handful of tiny loaders (islands, prefetch, actions,
server islands) and whatever island components you write.

The core `astro` package contains **no native code and no TLS
dependency**, so a scaffolded project can fetch it standalone from a
git tag. Native/optional pieces live in sibling packages you add
only when needed: `astro-db` (SQLite), `astro-image` (stb image
service), `astro-remote` (remote content + HTTPS).

## Table of contents

- [Feature tour](#feature-tour)
- [Astro vs astro-blood](#astro-vs-astro-blood)
- [Quick start](#quick-start)
- [CLI](#cli)
- [Routing](#routing)
- [Pages, layouts, components](#pages-layouts-components)
- [Islands](#islands)
- [Content collections](#content-collections)
- [Markdown and MDX](#markdown-and-mdx)
- [Remote content layer](#remote-content-layer)
- [i18n](#i18n)
- [Actions](#actions)
- [Sessions and auth](#sessions-and-auth)
- [Middleware](#middleware)
- [API routes](#api-routes)
- [Server islands](#server-islands)
- [Prefetch and view transitions](#prefetch-and-view-transitions)
- [Images](#images)
- [RSS and sitemap](#rss-and-sitemap)
- [Database (Astro DB-like)](#database-astro-db-like)
- [Env schema](#env-schema)
- [Hybrid rendering](#hybrid-rendering)
- [Server, dev toolbar](#server-dev-toolbar)
- [Deploy](#deploy)
- [Architecture](#architecture)
- [Example site](#example-site)
- [Testing](#testing)
- [Honest limits vs real Astro](#honest-limits-vs-real-astro)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [Sponsors](#sponsors)
- [License](#license)

## Feature tour

| Area | What you get |
| --- | --- |
| Routing | File-based `src/pages/**` with codegen (`[slug]`, `[...rest]`), layouts, 404 |
| Rendering | Zero-JS SSR, SSG prerender (incremental, HTML minified by default), per-page hybrid prerender/SSR |
| Islands | `client:load` / `client:visible` / `client:idle`, tiny loader, scripts only on pages with islands |
| Content | Markdown + MDX collections (imports, safe expressions), frontmatter schema validation, drafts, remote JSON collections (file/http/https, disk cache) |
| Markdown | CommonMark core + GFM tables/task lists/strikethrough/footnotes, heading anchors, reference links, autolinks, server-side syntax highlighting |
| i18n | Locale routing (default unprefixed), dictionaries with fallback, hreflang, per-locale SSG |
| Actions | Form actions that work without JS (PRG) and as JSON fetch (structured 422 errors) |
| Sessions | httpOnly cookie, TTL, CSPRNG tokens, argon2id password hashing, route guards, persistent session file (hashed tokens) |
| Middleware | Before-route chain, short-circuit, `ctx.locals`, response headers |
| API routes | JSON endpoints beside pages, 405 + `Allow`, body parsing |
| Server islands | `server:defer` fallback + fragment endpoint with full context |
| Images | `<Image>`-style srcset, real resize/transcode service, static variant pre-generation |
| Feeds | RSS + sitemap + robots, live and in static output (each file switchable) |
| Database | Real SQLite: schema builder, migrations, bound-parameter query builder |
| Env | Typed env schema (string/int/bool/url), required + defaults, fail-fast startup |
| Server | Concurrent worker-pool HTTP/1.1, keep-alive, pipelining, dev toolbar |
| CLI | `new` / `dev` / `build` / `preview` / `check` / `gen` |
| Deploy | Static adapter (Cloudflare Pages/Netlify/GitHub Pages) + server adapter (systemd + nginx) |

## Astro vs astro-blood

| | Astro (original) | astro-blood |
| --- | --- | --- |
| Runtime | Node.js | **None** — one native Blood binary |
| Page syntax | `.astro` files (frontmatter + template) | Blood functions returning `astro.Html` |
| UI components | React/Vue/Svelte/Solid/… islands | Vanilla-JS island factories (no JSX, no npm) |
| Routing | `src/pages/**` file-based | Same model, codegen to `routes.gen.blood` |
| Rendering | SSG, SSR, hybrid (`output`) | SSG, SSR, hybrid per page (`// astro: prerender = false`) |
| Content | Content collections + content layer | Markdown/MDX collections + remote JSON layer with cache |
| Markdown | CommonMark + remark/rehype plugins | CommonMark core + GFM renderer built in, no plugins; raw HTML escaped |
| MDX | Full MDX with imports/expressions | Imports alias registered/built-in components; safe expressions (no arbitrary JS) |
| Images | `<Image>` + Sharp service | `astro.image` + stb service; no WebP/AVIF |
| i18n | Routing + content per locale | Routing + dictionaries; no per-locale collections |
| Actions | `astro:actions` | `app.action` — form PRG + JSON, structured errors |
| Sessions | `astro:session` (driver-backed) | Cookie sessions, TTL, guards, persistent file store (hashed tokens) |
| Middleware | `onRequest` chain | Before-route chain + locals (no body rewrite) |
| API routes | Endpoints (`.ts`) | `app.api` JSON endpoints |
| Server islands | `server:defer` | Same model: fallback + fragment endpoint |
| Prefetch | `data-astro-prefetch` | Same attribute; `<link rel=prefetch>`, no Speculation Rules |
| View transitions | ClientRouter | Native same-origin transitions, no JS |
| DB | Astro DB (libSQL) | SQLite file, schema/query builder |
| Env | `astro:env` schema | Typed env schema, fail-fast |
| Dev toolbar | Full dev toolbar | Route/locale/render-ms/island-count bar (`ASTRO_DEV=1`) |
| Adapters | Cloudflare, Vercel, Netlify, Node, … | Static + plain VPS (systemd/nginx) |
| Ecosystem | npm integrations (Tailwind, …) | None — Blood packages only |
| Maturity | Production, years of development | v1.2.1 on pre-alpha Blood; honest limits below |

## Quick start

### Prebuilt release (no Blood needed for static/dynamic sites)

Download the release tarball/zip for your platform, verify it
against the published `SHA256SUMS`, extract, and run
`./install.sh` — it puts `astro-blood` + `astro-blood-dev` in
`~/.local/bin` and the primed Blood cache in
`~/.cache/astro-blood/primed` (the CLI finds it by itself).
Static sites, dynamic config sites (`mode=dynamic`, below —
sessions/actions/API interpreted by the binary itself),
`preview`, `check`, and `new --static/--dynamic` then work
with no Blood and no Node installed, and a first static or
dynamic build on a clean machine takes ~1-2 ms (Hugo: 22 ms
on the same content/box; see BENCHMARK.md). Blood-app builds/dev
additionally need Blood 0.0.29 on PATH; the primed cache
carries the package mirror and cuts that first native compile
from ~8.3 s to ~3.8 s measured (~1.2 s with
`ASTRO_BUILD_DEV=1`). Maintainers build the package with
`scripts/release.sh [version]` (binaries + primed cache +
checksums into `dist-release/`).

### From source

Requires Blood 0.0.29 (`blood --version`).

### New project (standalone)

```sh
# scaffold a starter that fetches core astro from the git tag
scripts/astro-blood.sh new my-site
cd my-site
# dev server with watch-restart + codegen + toolbar
../scripts/astro-blood.sh dev
```

The scaffold depends on
`github:0xLulzSec/astro-blood@v1.2.1` (`--path astro`) — core only,
no native code, so it builds and serves standalone. Add `astro-db`,
`astro-image`, or `astro-remote` from the same repo/tag when you
need them. For framework development, `ASTRO_BLOOD_PATH` overrides
the dependency with a local path.

### This repo / example site

```sh
# one-time: fetch the SQLite amalgamation (public domain, checksum-pinned)
scripts/fetch-sqlite.sh

# run the example blog (dev server on http://localhost:4321)
scripts/dev.sh
# or: blood run example.main

# static build into dist/ (incremental) + native server binary
scripts/build.sh
# or: PRERENDER=1 blood run example.main

# tests
blood test
```

## CLI

`scripts/astro-blood.sh <command>` (or
`blood run astro_cli.main -- <command>`):

| Command | What it does |
| --- | --- |
| `new <name>` | Scaffold a starter site (blog + island + layout) fetching core `astro` standalone from the v1.2.1 tag |
| `new <name> --static` | Scaffold a static template site (below), no Blood package needed |
| `new <name> --dynamic` | Scaffold a dynamic config site (below), no Blood package needed |
| `serve [dir] [port]` | Dynamic-mode server (sessions/actions/API); static mode: preview |
| `hash-password <salt>` | Argon2id hex of `$ASTRO_PASSWORD` for `site.dynamic` `users=` |
| `gen` | Scan `src/pages/**/*.blood`, regenerate `routes.gen.blood` |
| `dev` | Codegen + dev server with watch-restart and dev toolbar (separate dev binary, below) |
| `build` | Codegen + compile + incremental prerender to `dist/`; `mode=static`/`mode=dynamic` render templates with no compile |
| `preview` | Serve `dist/` statically (correct 404 handling) |
| `check` | Validate routes freshness, content frontmatter, env sanity |
| `help` | Usage |

Per-project settings live in `astro-blood.config` (see
`example/astro-blood.config`): `entry`, `root`, `pages`,
`routes_out`, `run_dir`, `dist`, `content`, `port`, plus build
switches — `mode=static` (template site, below), `layout`,
`public`, `site_url`, `codegen=false` (manual routing, skip gen),
`compress_html`, `adapter_files`, `emit_404`, `emit_headers`,
`emit_sitemap`, `emit_robots`, `emit_rss`, `incremental`,
`prerender_log`. The CLI passes the switches to the prerender
run as `ASTRO_*` env; the app applies them with
`app.apply_build_env()` in `main()` before prerendering (the
example, bench, and scaffold do). The wrapper
`scripts/astro-blood.sh` runs a cached native CLI binary
(`.astro-cache/astro-blood-cli`, rebuilt when `cli/main.blood` /
`cli/static.blood` changes), and `build` skips the native compile
when sources are unchanged (per-entry binary + stamp in
`.astro-cache/`; `ASTRO_FORCE_BUILD=1` rehashes and recompiles).
On a cold dynamic build the wrapper pre-compiles the site binary
in parallel with the CLI binary against the same Blood store.
`ASTRO_BLOOD_DB=/path` / `ASTRO_BLOOD_CACHE=/path` point every
compile (CLI, site, dev) at one shared Blood store + object
cache (the object cache is the dominant cold-build cost);
`scripts/prime-cache.sh` primes both into
`~/.cache/astro-blood/primed` for release packaging
(`scripts/release.sh` ships it with the prebuilt CLI/dev
binaries), and both the wrapper and the prebuilt CLI binary
auto-use that location. Honest scope: the shipped CLI binary
is the Hugo-prebuilt equivalent for static sites (1-2 ms cold
build); the shipped primed cache only partly transfers to
another machine (Blood keys cached objects by compiler/host
identity), cutting a first dynamic compile ~8.3 s -> ~3.8 s
rather than to the ~0.6-1.3 s a same-machine primed cache
gives — see BENCHMARK.md release round.
`ASTRO_BUILD_DEV=1` compiles the
site binary unoptimised (faster cold compile, slower serving).

The dev watcher is a separate binary (`astro_cli.dev.main`,
`.astro-cache/astro-blood-dev`, built on demand by the wrapper):
watch-restart needs `std.sys.Process`/`Signals`, whose machinery
(~1,100 compiler units) would otherwise be compiled into the
everyday CLI on every cold build. The main CLI runs child
commands through libc `system()` with shell-quoted arguments
instead of `std.sys.spawn_io` for the same reason. Direct use:
`blood run astro_cli.dev.main -- [dir]`.

### Static template mode (`mode=static`)

Hugo-style content sites whose pages are `.html`/`.md` templates,
rendered by the CLI binary itself — **building compiles no site
code at all**, so a cold build is just the (cached or shipped)
CLI binary rendering templates, like Hugo. Blood-app mode above
remains the full framework (SSR, actions, sessions, DB);
static mode is for sites that do not need server code.

```ini
# astro-blood.config
mode=static
pages=src/pages
layout=src/layouts/main.html
public=public
dist=dist
```

`src/pages/index.html` -> `/`, `about.md` -> `/about`,
`blog/index.md` -> `/blog`, `blog/hello.md` -> `/blog/hello`,
`404.html` -> `dist/404.html`; `public/**` is copied verbatim.
Pages take frontmatter (`--- title: … ---`, `draft: true` skips);
the layout wraps pages that are not full HTML documents.
Placeholders: `{{content}}`, `{{title}}` and any frontmatter
key (HTML-escaped), `{{counter}}` / `{{counter:N}}` for the
inline counter island. Markdown is CommonMark core + GFM
(tables, task lists, strikethrough, footnotes, reference
links, autolinks) — MDX components/expressions are Blood-app
mode. Raw HTML in markdown is escaped, never passed
through, in every mode; pages that need authored markup use
an `.html` template. Output is minified unless
`compress_html=false`, adapter files (404/`_headers`/sitemap/
robots/RSS from dated frontmatter) follow the same
`adapter_files`/`emit_*` switches, and unchanged outputs are
not rewritten. `dev` rebuilds on template change and serves;
`check` validates pages. Scaffold one with
`astro-blood new my-site --static`. The benchmark's static site
(`bench-static/`, byte-identical dist to the Blood-app bench
site) builds in ~2 ms warm; see BENCHMARK.md for cold numbers.


### Dynamic config mode (`mode=dynamic`)

The Hugo move applied to dynamic sites: **the prebuilt
`astro-blood` binary is the server template**, and the site
is data it interprets — `site.dynamic` directives plus
`src/pages` templates. Building or serving compiles no site
code, so a first build on a clean machine (no Blood, no
Node) is ~1.2 ms measured, vs Hugo's 22 ms and vs ~3.8 s for
a first Blood-app compile with the shipped primed cache
(BENCHMARK.md, dynamic-mode round; the bench site's dist is
byte-identical to the static/Blood-app bench dist).

```ini
# astro-blood.config
mode=dynamic
pages=src/pages
layout=src/layouts/main.html
public=public
dist=dist
port=4321
# optional: dynamic=site.dynamic session_ttl=86400
#           persist=true store_file=.astro-cache/dynamic-store.tsv
#           persist_sessions=true session_file=.astro-cache/dynamic-sessions.tsv
```

```
# site.dynamic — one directive per line
api GET /api/health json={"ok":true}
api GET /api/now json={"now":{{now}}}
api GET /api/me session=user
api GET /api/guestbook store=guestbook
api POST /api/echo echo
action guestbook kind=append store=guestbook fields=name,message required=name,message redirect=/guestbook
action login kind=login users=demo:<salt>:<argon2id-hex> redirect=/account
action logout kind=logout redirect=/
guard /account redirect=/login
```

Pages are file-routed templates like static mode
(`[slug]` -> `{slug}` param); frontmatter `prerender: true`
renders to `dist/` at build, the rest render per request
(SSR), `guard: /login` requires a session. Placeholders
beyond static mode: `{{session:key}}`, `{{query:key}}`,
`{{param:key}}`, `{{now}}`, `{{count:store}}`,
`{{counter}}` (island), `{{island:name}}` (client island
from `public/islands/name.js`), `{{server:name}}` (server
island fragment from `src/islands/name.html`, fetched from
`/_server-island/name` with full session/store context),
`{{#if session:user}}...{{else}}...{{/if}}`, and
`{{#each store:guestbook}}<li>{{name}}: {{message}}</li>{{/each}}`
(values HTML-escaped; island names are plain file stems —
letters, digits, `-`, `_`, nested with `/` — anything else
stays an unrendered placeholder). Actions POST to `/_actions/<name>`
with the Blood-app contract: plain form without JS (PRG
`?ok=1` / `?error=...`), JSON fetch gets `{ok,message,errors}`
with 422 on validation failure; `/_astro/actions.js` and
`/_astro/islands.js` are the built-in loaders. Sessions are
the Blood-app shape: `astro_session` cookie (httpOnly,
SameSite=Lax, TTL), 32 CSPRNG bytes, shared across the
8-worker pool, argon2id-verified `kind=login` (hash with
`ASTRO_PASSWORD=... astro-blood hash-password <salt>`),
guards redirect when logged out. Append stores and sessions
persist to small TSV files across restarts (sessions store
only SHA-256 token hashes; `persist_sessions=false` or
`persist=false` disables). Templates
and config are re-read per request, so `dev` and `serve`
are the same interpreter and edits are live. `build`
validates the config (bad directives fail the build),
renders prerendered pages + public + adapter files, and
writes `.astro-cache/dynamic-manifest.json`. Scaffold one
with `astro-blood new my-site --dynamic`; `bench-dynamic/`
is the benchmark site.

Honest scope: this is a declarative subset, not arbitrary
server code — API kinds are json/session/store/echo, action
kinds append/login/logout/session; no custom handlers,
middleware, DB/SQLite, i18n, MDX components, or image
service. Sites that need those use Blood-app mode below
and pay its first native compile. The store file is
rewritten atomically per append (small stores), and
interpreter serving throughput is not benchmarked.

## Routing

Drop a file in `src/pages/`, run `astro-blood gen`, and the route
appears. Codegen scans the tree and generates `routes.gen.blood`:

```
src/pages/index.blood        ->  /
src/pages/about.blood        ->  /about
src/pages/blog/index.blood   ->  /blog
src/pages/blog/[slug].blood  ->  /blog/{slug}
src/pages/docs/[...rest].blood -> /docs/{rest...}
```

Manual registration by file path also works — the route is derived,
Astro style:

```blood
app.page_file("src/pages/index.blood", home_page)          // /
app.page_file("src/pages/blog/[slug].blood", post_page)   // /blog/{slug}
```

Page files follow a namespace convention (documented in
`cli/main.blood`); `astro-blood check` verifies the generated
routes are fresh. Unknown paths render the 404 page; the static
adapter writes `404.html`.

## Pages, layouts, components

Components are plain Blood functions returning `astro.Html`; props
are parameters, the default slot is an `Html` parameter, named
slots are extra parameters. Text is escaped by default; raw HTML
is explicit via `astro.html_raw`.

```blood
namespace example

pub fn home_page(ctx: astro.Context) -> str {
    let counter: astro.Html = astro.island_load("counter", "{\"start\": 3}",
        astro.html_raw("<button type=\"button\">Count: 3</button>"))
    "<h1>Hello</h1>${counter.render()}"
}
```

Layouts wrap pages and emit island/prefetch/server-island scripts
**only** when the page actually contains those features — a page
with no island ships no island JavaScript (verified: the example
about page contains zero island script tags; opt-in prefetch script
only where a prefetch link is used).

## Islands

```blood
astro.island_load("counter", props_json, fallback_html)     // client:load
astro.island_visible("counter", props_json, fallback_html)  // client:visible
astro.island_idle("counter", props_json, fallback_html)     // client:idle
```

Hydration is done by a tiny loader (`/_astro/islands.js`) using
IntersectionObserver for `visible` and requestIdleCallback for
`idle`. Island components are small vanilla-JS factories:

```js
AstroBlood.register("counter", (el, props) => {
  let count = props.start || 0;
  const btn = el.querySelector("button");
  btn.addEventListener("click", () => { count += 1; btn.textContent = "Count: " + count; });
});
```

There is no React/Vue/Svelte renderer and no JSX — see limits.

## Content collections

Markdown **and MDX** files with frontmatter, validated
against a schema at load time. Invalid entries are reported and
excluded; drafts are filtered out.

```blood
let schema = astro.Schema {
    required: ["title", "description", "date"],
    booleans: ["draft"],
    dates: ["date"],          // YYYY-MM-DD
}
let loaded = astro.load_collection("example/src/content/blog", schema)
// loaded.0: valid entries, loaded.1: validation errors
```

SSG prerenders one page per collection entry; RSS and the sitemap
are generated from the same collection.

## Markdown and MDX

Markdown is CommonMark core plus GFM extensions: ATX/setext
headings with anchor ids + links, paragraphs with hard/soft
breaks, emphasis (including `_` intraword rules),
strikethrough, code spans (multi-backtick), links/images
(inline with balanced brackets/parens and titles,
reference-style with titles on the next line, autolinks and
bare URLs), ordered (with `start`)/unordered/nested/loose/
task lists, nested blockquotes with lazy continuation,
thematic breaks, indented and fenced (``` / ~~~) code with
server-side syntax highlighting (keywords/strings/comments/
numbers as `tok-*` spans), backslash escapes, entity
references, GFM tables with alignment and escaped pipes, and
footnotes with indented continuations. The one deliberate
divergence from CommonMark is safety: raw HTML is escaped,
never passed through (below). Input is
escaped before markup generation, so raw HTML in markdown never
passes through. Link and image URLs are allowlisted: `http`,
`https`, `mailto` and `tel` schemes, schemeless URLs, and
`data:` raster images pass; everything else (including
obfuscated `javascript:` and scriptable `data:` URLs) becomes
`#`. The same policy applies to static/dynamic markdown.

`.mdx` entries embed components in the markdown:

```mdx
<Counter start="5" />
<Callout type="warn">Careful — **markdown** works inside.</Callout>
<Badge>new</Badge>
```

Built-ins are `Counter` (island), `Callout`, and `Badge`; register
your own with `app.register_component` (props in all forms,
markdown children, nesting; unknown components are escaped, never
raw). Frontmatter is schema-validated exactly like `.md`, and
frontmatter fields are expression variables (`{title}`,
`{frontmatter.title}`, `{slug}`).

MDX imports, exports and expressions work without executing
JavaScript:

```mdx
import { Badge as Pill } from "./components"
import Card from "./Card"
export const count = 2 + 3

# {frontmatter.title} — {count * 2} items
<Pill>{count > 4 ? "many" : "few"}</Pill>
<Card title={frontmatter.title} count={count}>total {count}</Card>
{count > 4 && <Badge>yes</Badge>}
```

Imports never load code: an imported name renders only when a
component of that original name is registered or built in
(aliases included); anything else stays escaped literal text.
`export const/let/var` defines variables from safe literal
expressions. Expressions — in text, children and props — are
evaluated by a small safe evaluator: literals, variables,
member access into caller/frontmatter variables, arithmetic,
comparison, logic, ternary, template literals and array
literals. Function calls, unknown identifiers and assignment
are rejected (literal text / empty prop), so
`{process.exit()}` can never run. Caller variables come from
`app.render_mdx_with_vars(md, vars)` /
`ctx.render_mdx_with_vars(...)`.

## Remote content layer

```blood
let loaded = astro_remote.load_remote_collection(
    source, schema, ".astro-cache", ttl_seconds, now)
```

Loads a JSON collection (array, or `{"data": [...]}`) from a local
file, an `http://` URL, or an `https://` URL (TLS 1.3 via Blood's
official `tls`/`tls.io`/`tls.awslc` packages: system trust roots,
SNI, certificate verification; `astro_remote.https_get_with_ca`
for a private CA). Same schema validation as local collections;
entries are kind `remote`, and `body`/`content` renders as
markdown.

Results are cached on disk in `.astro-cache/` keyed by
blake3(source) with a TTL; when a refetch fails, stale cache is
used with an error note. `HTTPS_PROXY`/`https_proxy` is honoured
(HTTP CONNECT, Basic auth from userinfo, `NO_PROXY` bypass,
fail-closed; the target is resolved and validated locally and
the CONNECT authority is the validated IP literal, so the proxy
never resolves the target name inside its own network) —
verified live against public internet
(raw.githubusercontent.com fetched over CONNECT+TLS,
schema-validated). The example `/remote` page demonstrates it;
`REMOTE_CONTENT` env overrides the source.

## i18n

```blood
app.with_i18n(["en", "id"], "en")
```

Default locale is unprefixed (`/about`), others are prefixed
(`/id/about`). `astro.t(ctx, key)` looks up dictionaries with
fallback to the default locale; `astro.hreflang_head(ctx)` emits
alternate + x-default links; `localized_path` builds switcher
links. SSG prerenders every locale and the sitemap lists them.
The example home/about/nav are translated (en/id) with a language
switcher and per-locale `lang`.

## Actions

```blood
app.action("guestbook", guestbook_action)   // POST /_actions/guestbook
```

- Plain HTML form, no JS: works, PRG redirect (`?ok=1` /
  `?error=…`).
- Fetch JSON: structured `{ok, message, errors}`; validation
  failure is 422.
- `/_astro/actions.js` progressively enhances `data-action-form`
  forms.
- Handlers validate input and can write DB rows
  (`result.db_insert`) and set/clear sessions through the
  framework-mediated result.

Example: the guestbook validates name/message, lists entries, and
persists them in SQLite across restarts.

## Sessions and auth

Cookie session (`astro_session`, httpOnly, SameSite=Lax, TTL),
store shared across the worker pool with expiry purge.
`ctx.session_get(key)` reads; actions set/clear sessions;
`app.guard("/account", check)` redirects when logged out. Guarded
routes are excluded from SSG and the sitemap.

Sessions persist across restarts with a session file:

```blood
app.with_session_file(".astro-cache/sessions.tsv")
```

`serve()` restores the file into the shared store at startup
and rewrites it atomically on every session mutation;
`App.handle_request` loads it once and saves after mutations.
Only the SHA-256 hash of each token is written, never the
token itself, so a leaked file cannot be replayed as a
cookie. Decoding is strict and fail-closed (bad header,
malformed line or duplicate hash rejects the whole file).
Keep the file in a private directory — it holds session data
values. Dynamic mode persists sessions by default
(`.astro-cache/dynamic-sessions.tsv`, same format;
`persist_sessions=false` disables). A new login always
rotates the token and destroys the previous session.

Tokens are 32 bytes from the `std.sys.Random` CSPRNG, hex-encoded,
fail-closed if the CSPRNG fails. `astro.hash_password` /
`astro.verify_password` are argon2id (19 MiB, t=2) with
constant-time compare. The example demo login is
`demo` / `astro-blood`, stored only as salt+hash; wrong password
is 422 with no cookie. `/account` redirects to `/login` until
logged in; logout clears the cookie.

## Middleware

```blood
app.use(fn(mut ctx) -> Option<Response> { ... })
```

Chain runs before every route (page/API/action/server
island/RSS); returning `.Some(response)` short-circuits.
`ctx.set_local` / `ctx.local` shares data with pages, API routes,
and server islands (Astro.locals); `header:<name>` locals become
response headers. Example: request-id + `x-response-time-ms` on
every response, and an `/admin` 401 wall. Middleware is
before-only — it cannot rewrite the response body afterwards.

## API routes

```blood
app.api("GET", "/api/posts", posts_api)
```

JSON endpoints beside pages. `ctx.body_field` parses JSON/form
bodies (flat string/number/bool fields); wrong method on a known
pattern is 405 JSON + `Allow` header. Handlers return `ApiResult`
so the framework can apply session/state/DB mutations for stored
handler functions. Example: `/api/health`, `/api/slow`
(deliberately slow, proves the worker pool), `/api/posts` from the
collection, `/api/guestbook` GET/POST persisted in SQLite.

## Server islands

`server:defer`: the page ships with a fallback placeholder, the
real fragment loads separately with full context (session,
locals, DB rows, now):

```blood
app.server_island("stats", stats_fragment)
// in a page:
astro.server_island("stats", astro.html_raw("Loading server stats…"))
// fragment endpoint: GET /_server-island/stats
```

`/_astro/server-islands.js` fetches and swaps; it is emitted only
on pages with a placeholder. The static adapter prerenders the
fallback only. Example: a stats widget on the home page (server
time + guestbook count + request id).

## Prefetch and view transitions

```html
<a href="/blog" data-astro-prefetch="viewport">Blog</a>
```

Modes: `hover` (bare attribute = hover), `viewport`, `load`,
`false`. `/_astro/prefetch.js` warms same-origin pages once each,
respecting `navigator.connection.saveData` and 2g/slow-2g; the
script is emitted only on pages containing a prefetch link.
Helper: `astro.prefetch_link(href, text, mode)`.

View transitions: `astro.view_transitions_head()` enables native
same-origin transitions with no JavaScript.

## Images

```blood
astro.image("/hero.png", "Crimson drop", [320, 640, 960])
```

Emits `srcset`/`sizes`/lazy markup pointing at the image service:

```
GET /_image?src=/hero.png&w=320&fmt=png|jpeg|bmp&q=82
```

With the optional `astro-image` package installed, this really
resizes/transcodes files under `public/` (vendored stb compiled
into the binary) with immutable cache headers, a traversal +
symlink-escape guard (a `public/` symlink resolving outside the
root is a 404; static/dynamic copies never follow symlinks), and
a bounded content-keyed variant cache (128 entries / 32 MiB per
worker, source re-hashed per request so edits never go stale);
corrupt or truncated input (including a BMP whose pixel rows are
missing — never zero-filled) is 415. SVG passes through. Without
astro-image, core answers 501 for `/_image`. The static adapter
pre-generates real variants into `dist/_image/` (the manifest
records each variant's outcome). No WebP/AVIF — stb has no WebP codec —
and no EXIF handling.

## RSS and sitemap

- `/rss.xml` from the content collection, newest first, with
  title/link/guid/description and RFC 822 `pubDate`; alternate
  link in the layout head; written by the static adapter.
- `/sitemap.xml` lists routes + collection entries + locales
  (guarded/SSR-only routes excluded), served live and written to
  `dist/`; `robots.txt` likewise.

## Database (Astro DB-like)

Real SQLite via the optional `astro-db` package (vendored
public-domain amalgamation compiled in; `sqlite3.c` is fetched by
`scripts/fetch-sqlite.sh` with a pinned SHA-256, not committed):

```blood
let table = astro_db.Table.new("guestbook")
table.id(); table.text("name"); table.text("message"); table.timestamps()
app.with_db("example.db", [table])   // migrated on serve

// in an action handler (stored fn, no service needed):
result.db_insert.push(("guestbook", [("name", .Text(name))]))
// in a page:
for row in ctx.db_table_rows("guestbook") { row.text("name") }
```

Schema builder, idempotent migrations, bound-parameter query
builder (`where_eq` / `where_op` / `order` / `limit` / `offset`).
Direct driver use (`provide { astro_db.Sqlite }`):
`db_open`, `db_migrate`, `db_insert`, `db_select` with `Query`,
`db_find`, `db_delete`, `db_count` — bound parameters everywhere,
so injection strings are stored as data (tested). The example
guestbook persists across restarts (verified live).

## Env schema

```blood
let schema = astro.EnvSchema.new()
schema.int("PORT", "4321")
schema.url("SITE_URL", "https://example.com")
schema.bool("ASTRO_DEV", "false")
schema.required_string("API_KEY")
let loaded = astro.load_env(schema)  // (values, errors); fail fast on errors
app.with_env(loaded.0)               // astro.env(ctx, "SITE_URL")
```

Typed vars (string/int/bool/url), required + defaults, validated
at startup reporting all problems at once; typed access via
`astro.env` / `env_int` / `env_bool`. The example declares
PORT/SITE_URL/ASTRO_DEV/PRERENDER/DIST_DIR/DB_PATH (plus WORKERS)
and refuses to serve on invalid env. Note: fail-fast prints
errors and refuses to serve, but the process still exits 0 — check
stderr.

## Hybrid rendering

Per-page render mode, like Astro's `export const prerender`:

```blood
// in a page file — codegen reads the marker:
// astro: prerender = false
```

or programmatically `app.page_mode(pattern, page, "ssr" |
"prerender")` / `app.set_page_mode(...)`, with
`app.with_output("hybrid" | "server" | "static")` setting the
default. SSR pages are excluded from `dist/` and the sitemap and
render per request; prerender pages stay static even under
`output: server`. Example: `/now` is SSR-only (live server time),
`/changelog` is always prerendered.

SSG itself is incremental: `app.prerender_report(dist)` returns
written/skipped/pages, and a blake3 manifest in a sibling
`.astro-cache/` directory (build cache, not deploy output — it
no longer ships inside `dist/`) skips unchanged pages, adapter
files, and public assets. `app.incremental = false` always
rewrites everything and keeps no manifest.

Prerendered HTML is minified by default (Astro `compressHTML`):
whitespace collapsed, comments dropped, safe attribute values
unquoted, redundant `type`/`method` and boolean attribute
values removed — `<pre>`/`<textarea>` verbatim,
`<script>`/`<style>`/`<title>` only end-trimmed, inline spacing
preserved. `app.with_compress_html(false)` (or
`compress_html=false` in config) ships pages byte-for-byte.
Page-cache entries are minified the same way. `astro.minify_html`
is public for direct use.

## Server, dev toolbar

Concurrent worker-pool HTTP/1.1 server in Blood, with
keep-alive, pipelining, one-write responses, and static files
from `public/`.

**Keep-alive, as implemented** (`astro/lib.blood`, `astro.serve`):
HTTP/1.1 connections stay open by default and close on
`Connection: close`; HTTP/1.0 connections close by default and
stay open only on `Connection: keep-alive`. Responses carry
`connection: keep-alive` or `connection: close` to match, plus
`content-length`, so the next request on the same socket is
unambiguous. Leftover bytes after a request body are kept as
the start of the next request, so pipelined requests already in
the buffer are answered in order without another read. A
connection serves at most **100,000 requests**, then closes.
Fairness: after each response, if other connections are
waiting, the connection goes back to the shared worker queue
instead of staying with its worker; an idle keep-alive
connection is polled briefly (10 ms) and handed back to the
queue rather than blocking a worker in a read, so idle
connections do not pin workers while others wait. When the
queue is empty the same worker keeps serving the connection
with no hand-off. There is no configurable idle timeout and
no `Keep-Alive: timeout=…, max=…` response parameters: an
idle connection stays open until the client closes it, the
100,000-request cap is reached, or the process stops, so put a
reverse proxy with its own idle timeout in front when that
matters (see `deploy/`). The close rules and pipelined
splitting are unit-tested (`keep-alive request splitting and
close rules` in `astro/lib_tests.blood`).

Two sibling servers differ, honestly: dynamic config mode
(`cli/dynamic.blood`) also keeps connections alive (same
100,000-request cap, pipelined leftovers preserved) unless the
client sends `Connection: close`, but a worker holds its
connection while waiting for the next request, so an idle
dynamic-mode connection occupies one of its 8 workers; and
`preview` (`cli/main.blood`) is a single-threaded static file
server that answers one request per connection with
`connection: close` — no keep-alive there.

Each worker builds its own App through the
shareable `astro.AppFactory` service; sessions/state/DB snapshot
live in one `Shared<Mutex<SharedState>>` with outcome-diff merge,
so concurrent logins/appends never overwrite each other and a
slow handler blocks only its worker (example `/api/slow` ~1.6 s
while `/api/health` answers in ~2 ms). `WORKERS` env sets pool
size (default 8). No HTTP/2 and no TLS termination — put
nginx/Caddy in front (see `deploy/`).

With `ASTRO_DEV=1` (`scripts/dev.sh`, `astro-blood dev`) a dev
toolbar bar shows route, locale, render ms, island count, and
sitemap/RSS links. It is injected at dispatch, so prerender and
production never contain it.

## Deploy

**Static adapter** — `dist/` ships `404.html`, `_headers`
(security + immutable `/_astro/*`), `sitemap.xml`, `robots.txt`,
`rss.xml`, and pre-generated image variants: ready for Cloudflare
Pages, Netlify, or GitHub Pages. Every adapter file is
optional: `app.with_adapter_files(false)` writes none of them
(Hugo `disableKinds` style — the live `/rss.xml` and
`/sitemap.xml` routes still answer on the server adapter), and
`app.emit_rss = false` etc. drop individual files; the same
switches exist as `adapter_files` / `emit_*` config keys.
Unemitted files are not generated at all.

**Server adapter** — the same binary under systemd + nginx;
templates in `deploy/` (`astro-blood.service`, `nginx.conf`),
guide in [docs/DEPLOY.md](docs/DEPLOY.md).

No Cloudflare Workers / Vercel / Netlify Functions SSR adapter and
no Tailwind integration — see limits.

## Architecture

The Blood workspace (`workspace.blood`, toolchain 0.0.29) has
seven members — `astro`, `astro-db`, `astro-image`,
`astro-remote`, `example`, `cli`, and `bench` — each with its
own `package.blood` (all version 1.2.1). Everything else in the
tree is templates, benchmark sites, deploy files, scripts, or
docs, not a workspace package.

```
astro/            core framework package (namespace astro) — no native code, no TLS dep
  lib.blood       routing, components, islands, collections, markdown/MDX,
                  SSG + incremental prerender, adapters, worker-pool
                  keep-alive server, dev toolbar, RSS/sitemap, middleware,
                  API, server islands, prefetch, hybrid rendering,
                  DbHook/ImageHook interfaces
  data.blood      shared data types / state
  env.blood       env schema validation + typed access
  lib_tests.blood
  package.blood
astro-db/         optional SQLite package (namespace astro_db), depends on astro
  db.blood        driver, schema/query builder, migrations
  db_tests.blood
  vendor/         sqlite3.h (public domain); sqlite3.c fetched, not committed
astro-image/      optional image service package (namespace astro_image), depends on astro
  lib.blood       stb resize/transcode FFI
  lib_tests.blood
  vendor/         stb headers + astro_image.c (public domain)
astro-remote/     optional remote content package (namespace astro_remote), depends on astro
  remote.blood    JSON collections from file/http/https, disk cache, proxy support
  remote_tests.blood
cli/              CLI package (namespace astro_cli, entry astro_cli.main)
  main.blood      new/gen/build/preview/check/serve/hash-password, scaffolds,
                  single-threaded preview server (connection: close)
  static.blood    mode=static template renderer (no site compile)
  dynamic.blood   mode=dynamic interpreter + its own keep-alive worker-pool server
  dev.blood       separate dev binary: watch-restart + codegen (split out so
                  the everyday CLI stays cheap to cold-compile)
  main_tests.blood
example/          example blog package (namespace example, entry example.main)
  main.blood, pages.blood, layouts.blood, components.blood
  routes.gen.blood  generated by `astro-blood gen` from src/pages/**
  src/pages/      file-routed pages; src/content/ blog + remote.json
  public/         static assets; astro-blood.config; main_tests.blood
bench/            benchmark app package (namespace bench, entry bench.main)
  main.blood, astro-blood.config, public/, load.py, run_bench.py,
  results*.json
bench-static/     mode=static benchmark site (templates, no package)
bench-dynamic/    mode=dynamic benchmark site (site.dynamic + templates, no package)
bench-sites/      equivalent benchmark sites in other frameworks (see BENCHMARK.md)
deploy/           systemd unit + nginx snippet (server adapter)
docs/DEPLOY.md    static + server deploy guide
scripts/          astro-blood.sh (cached-binary CLI wrapper), dev.sh, build.sh,
                  gen.sh, fetch-sqlite.sh, gen-hero.py, install.sh,
                  prime-cache.sh, release.sh
workspace.blood   Blood 0.0.29 workspace (seven members above)
package.lock      pinned official deps (tls stack) — committed
BENCHMARK.md      benchmark method, rounds, and raw-data notes
CHANGELOG.md      release history
```

Design notes, learned from Blood's rules:

- Stored handler functions cannot capture closures or carry
  services, so dependencies reach handlers as data in `Context`,
  and mutations (session/state/DB) return through framework-
  mediated result types (`ApiResult`, action results).
- Each server worker builds its own `App` via the shareable
  `astro.AppFactory` service; shared state merges by outcome diff
  under a lock, handlers run unlocked.
- Core exposes `DbHook` / `ImageHook` service interfaces with
  `*.None` defaults, so DB/image/remote stay optional packages
  and the core scaffold fetches standalone from a git tag.
- Escape by default everywhere: components, markdown, MDX,
  frontmatter, RSS/XML, JSON.

## Example site

`example/` is a small blog proving the whole feature set:
home (three islands: load/visible/idle, image component, latest
posts, server-island stats), about (zero island JS), blog index +
posts (markdown + MDX), `/remote`, guestbook (actions + SQLite),
login/account (sessions + guard), `/admin` (middleware 401),
`/now` (SSR-only), `/changelog` (always prerendered), en/id i18n.

Verified behavior includes: all routes/assets 200; `/id` renders
Indonesian with hreflang; guestbook action 422 JSON on invalid,
303 PRG on form post, entries persist across restarts; demo login
argon2id-verified, wrong password 422 with no cookie; `/api/slow`
does not block `/api/health`; SSG prerenders both locales with
guarded/SSR routes excluded; incremental prerender skips
unchanged outputs.

## Testing

```sh
blood test   # 60/60 on Blood 0.0.29
```

Tests cover routing/codegen, islands, collections + schema,
markdown GFM, MDX components, remote parse/schema/cache/proxy,
i18n, actions, sessions + password hashing, middleware, API
routes, server islands, prefetch, image service, RSS, DB
CRUD/injection/persistence, env validation, hybrid modes,
incremental prerender, worker-pool concurrency, and the example
site end to end.


## Benchmark

Six-framework head-to-head on **equivalent sites** (home counter,
about, blog post, all prerendered; `bench/` + `bench-sites/`),
clean 4 vCPU / 8 GiB machine, same load generator (32 keep-alive,
5 s, median of 3 interleaved rounds). Full method, raw data, and
caveats in [BENCHMARK.md](BENCHMARK.md).

| | astro-blood | Hugo | Astro | Nuxt SSG | Eleventy | Next SSG |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| GET / | **76,917 rps** | 61,580 | 25,051 | 20,341 | 13,375 | 10,705 |
| GET /about | 61,900 rps | **71,054** | 21,662 | 20,218 | 13,132 | 11,857 |
| GET /blog/… | **55,943 rps** | 50,655 | 18,688 | 15,372 | 11,787 | 8,110 |
| Build (warm) | **0.003 s** | 0.022 s | 0.592 s | 3.327 s | 0.322 s | 1.560 s |
| Cold start | **0.004 s** | 0.029 s | 0.135 s | 0.108 s | 0.231 s | 0.245 s |
| Server RSS | **3.2 MB** | 62.8 MB | 115.3 MB | 113.0 MB | 138.8 MB | 127.9 MB |
| Home HTML / JS | **189 B / 56 B** | 240 B / 56 B | 233 B / 84 B | 1,129 B / 193,779 B | 192 B / 56 B | 1,462 B / 368,141 B |
| dist size | **382 B** | 436 B | 494,122 B | 1,530,714 B | 387 B | 9,982,291 B |

astro-blood leads build (warm CLI compile cache; a forced
recompile is 0.034 s and the first-ever Blood-app build
9.6 s — but static and dynamic config modes now cold-build
in ~1 ms from the prebuilt binary with no compile at all,
beating Hugo's 22 ms; see the dynamic-mode round in
BENCHMARK.md), dist size (adapter files
off, matching Hugo's `disableKinds` bench config; on by
default they add 582 B), cold start, memory, and page weight;
serving is astro-blood/Hugo at noise-level distance (Hugo took
`/about` this run), both ~3x the next framework.
Prerender-mode pages are served
from an in-memory per-worker cache with ETag/304 and
precompressed gzip; static files likewise after one disk read;
the counter is a self-contained inline island
(`astro.counter_island`, no generic loader).

## Honest limits vs real Astro

- **Not `.astro` syntax compatible.** Components and pages are
  Blood functions, not `.astro` files with a frontmatter script
  block.
- **No React/Vue/Svelte/Solid components.** An island is a
  vanilla-JS factory registered with the loader. No JSX, no
  framework renderer, no npm ecosystem, no Tailwind integration.
- **Codegen is a manual step outside dev.** `astro-blood dev`
  watches and regenerates; `gen`/`build`/`check` regenerate or
  verify. Page files must follow the namespace convention in
  `cli/main.blood`.
- **Markdown is CommonMark core + GFM, with one safety
  divergence**: raw HTML blocks/inline HTML are escaped, never
  passed through, and link/image URLs are allowlisted — both
  deliberate, so untrusted markdown cannot inject markup.
  Syntax highlighting is a small tokenizer
  (keywords/strings/comments/numbers), not a grammar. MDX
  imports alias registered/built-in components only (no code
  is loaded) and expressions are the safe subset above, not
  arbitrary JavaScript.
- **Remote content is flat JSON objects only**, fetched at
  startup/build — not per request. Cache TTL is whole-collection.
  https:// uses Blood's pre-alpha/unaudited TLS stack
  (`tls.awslc`); IPv4 only after DNS resolution, no client
  certificates, no redirects. The root must provide
  `tls.awslc.Sys`/`tls.awslc.Live` and carry a direct `tls.awslc`
  dep.
- **DB is SQLite only** (no remote/libSQL Astro DB), one file,
  opened per request to load rows / apply action inserts (writes
  serialized across workers, busy-retried) — not a connection
  pool. SSG pages render without DB rows. `sqlite3.c` (8.9 MB) is
  fetched by `scripts/fetch-sqlite.sh`, not committed; it is only
  needed when using `astro-db`.
- **Env fail-fast prints errors and refuses to serve**, but the
  process still exits 0 (no exit-code API used yet); check stderr.
- **Image service**: PNG/JPEG/BMP resize/transcode (stb,
  astro-image package). No WebP/AVIF (stb has no WebP codec), no
  EXIF. Without astro-image, `/_image` answers 501.
- **Server is a worker pool, still single-process**: HTTP/1.1
  keep-alive up to 100,000 requests per connection (details in
  [Server, dev toolbar](#server-dev-toolbar)), with no
  configurable idle timeout and no `Keep-Alive` response
  parameters; `preview` closes after every request. No HTTP/2,
  no TLS termination (put nginx/Caddy in front — see
  `deploy/`).
- **Adapters are static + plain VPS only** (no Cloudflare
  Workers/Vercel/Netlify Functions SSR adapter).
- **Sessions persist via the session file** (opt-in in
  Blood-app mode, default in dynamic mode; hashed tokens,
  strict decode), shared across the worker pool, single
  process — there is no cross-host session store, and
  sessions are absent in SSG, so guarded/action pages need
  the server adapter. Action `state` (non-session) is still
  in-memory and resets on restart. Session tokens are 32
  CSPRNG bytes; Blood's crypto is pre-alpha/unaudited
  upstream.
- **Dynamic config mode is a declarative subset** (see above):
  config-declared API/action kinds, guards, template
  placeholders/conditionals/loops, islands — no custom
  handlers, middleware, DB, i18n, MDX, or image service, and
  its serving throughput is unbenchmarked. It exists so a
  dynamic site's cold build is Hugo-class (~1.2 ms) without
  pretending the Blood-app compile got faster; Blood-app
  cold build is unchanged (~3.8 s primed cross-machine).
- **i18n is routing + dictionaries only**: no locale content
  collections, pluralization, or Accept-Language negotiation.
- **Middleware is before-only**: it can short-circuit and set
  locals/headers, but cannot rewrite the response body after the
  route runs.
- **API routes return `ApiResult`**, not a bare `Response`, so
  the framework can apply session/state/DB mutations for stored
  handlers. JSON body parsing is flat string/number/bool fields.
- **Server islands need the server adapter** for the fragment
  endpoint; the static adapter prerenders only the fallback.
  Prefetch uses `<link rel=prefetch>` (no Speculation Rules).
- **Standalone scaffold fetches core `astro` only** from the
  v1.2.1 tag; DB/image/remote are opt-in packages from the same
  repo. Verified with a local git tag without `sqlite3.c`:
  scaffold builds and serves.
- Blood itself is pre-alpha; expect upstream breaking changes.

## Roadmap

- Deploy the example demo publicly (subdomain) as a live proof.
- Submit to awesome-blood.
- HTTP/2 and TLS termination in the server adapter.
- WebP encode (needs a codec stb does not provide).
- Per-locale content collections and Accept-Language negotiation.
- Connection-pooled DB access; exit codes for env fail-fast.

## Contributing

Issues and pull requests welcome:
https://github.com/0xLulzSec/astro-blood

Design rules:

- Zero JS unless an island (or an opt-in feature) asks for it.
- Escape by default; raw HTML is always explicit.
- Core `astro` stays free of native code and heavy deps —
  optional capability goes in a sibling package behind a hook
  interface.
- Every feature claim in this README must be backed by a test or
  a live check; limits are documented, not hidden.
- Run `blood test` before submitting; add tests for new behavior.

## Sponsors

astro-blood is an independent open-source project. If it is useful
to you, consider sponsoring its development:

- GitHub Sponsors: https://github.com/sponsors/0xLulzSec

## License

MIT. Vendored stb headers and the SQLite amalgamation are public
domain. Astro is a trademark of its respective owners; this
project is an independent reimplementation of its concepts in
Blood and is not affiliated with or endorsed by the Astro project
or by Anomaly/Blood.

---

Built with [Blood](https://blood-lang.org) 0.0.29 · v1.2.1 ·
[Changelog](CHANGELOG.md) · [Deploy guide](docs/DEPLOY.md)
