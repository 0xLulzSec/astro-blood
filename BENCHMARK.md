# Benchmark: astro-blood vs Astro, Next, Nuxt, Hugo, Eleventy

## 2027-01-02 tuning round: /about serving + forced recompile (instabox `bloodstack`, Blood 0.0.29)

Target: the two remaining Hugo losses from the final round
below — `GET /about` 61,900 vs 71,054 rps and forced
recompile 0.034 vs 0.022 s. Same bench site (`bench/`, 3
prerendered pages, 8 workers), same load generator
(`bench/load.py`: 32 keep-alive connections, 5 s runs), same
build commands. Machine: instabox `bloodstack` (4 vCPU /
8 GiB, load ~0.4-0.7 before the run; the load generator
shares the box, as in every round). Hugo 0.173.2 binary
downloaded for this round and measured in the same session
(`hugo server --disableLiveReload`, canonical `/about/`;
build `./hugo --cleanDestinationDir`, median of 5). Serving
runs interleaved before/after/Hugo with rotating order,
median of 3 reported; the "before" binary is the pre-tuning
build from the same tree.

Profile of the cached `/about` path, per request: the
connection was handed back to the worker queue after **every**
response when others waited (channel send/recv + wakeup +
page-cache locality migration per request), the request was
parsed by `split()`-based code allocating ~20 strings for a
3-header GET, dispatch re-ran route/guard pattern matching
(segment splits), a session-cookie split/trim, and a clock
read before checking the page cache, and the response head
was rebuilt and body/headers cloned per hit. Forced
recompile profile: `blood build` itself 0.031 s of the
0.036 s total (warm store; prerender 0.001 s, CLI startup
~0.001 s) — the compiler invocation is the floor, `--dev`
compiles no faster (0.035 s).

What changed:

- **Batched fairness**: a worker serves up to 4 requests per
  checkout before handing the connection back when others
  wait (batch 16 measured the same throughput within noise
  but p99 ~5 ms; batch 4 keeps p99 ~1.5-1.7 ms). The idle
  poll is skipped when the queue is empty.
- **Precomputed wire bytes**: cache entries (page, static,
  built-in loaders — loaders are now memoized instead of
  rebuilt + re-gzipped per hit) store the full serialized
  response for both connection variants at entry time; a hit
  is one clone + one write. 304/gzip paths clear the wire
  bytes and serialize fresh.
- **Fast dispatch**: a cache hit needs no route/guard
  matching, clock read, or shared-state lock (eligibility was
  proven when the entry was stored; GET/no-query/not-dev/
  no-session-cookie still checked per request, the cookie
  check allocation-free). Literal route patterns match by
  equality instead of segment splits.
- **Leaner request parser**: offset scanning, slices only for
  fields kept; one recv scratch buffer reused per checkout.
- **Content-addressed binary cache** (`.astro-cache/binaries/`):
  compiled site binaries keyed by the full source stamp +
  dev/opt flavour + `BLOOD_CPU` + compiler identity.
  `ASTRO_FORCE_BUILD=1` still rehashes every source, then
  restores the cached binary when that exact stamp was built
  before; branch switches back to a built state and deleted
  server binaries restore the same way.
  `ASTRO_NO_BINARY_CACHE=1` disables restore and store.

### Serving, interleaved (rps, median of 3 x 5 s; p50/p99 ms)

| GET /about | rps | p50 | p99 | Errors |
| --- | ---: | ---: | ---: | ---: |
| **astro-blood after** | **93,775** | **0.1** | 1.5 | 0 |
| astro-blood before | 65,305 | 0.5 | **0.6** | 0 |
| Hugo 0.173.2 (`/about/`) | 61,771 | 0.4 | 2.0 | 0 |

Runs — after: 96,869/79,408/93,775; before:
74,127/65,305/59,650; Hugo: 61,771/74,298/61,339. After beat
before in every interleaved pair (+22% to +57%) and Hugo in
every round. `GET /` (2 interleaved pairs): before
87,429/77,341, after 88,091/98,788. Absolute numbers are
higher than the final round below (different box/session,
Blood 0.0.29 vs 0.0.28) — the interleaved before/after is
the comparison, and at ~95k rps the Python load generator
on the same 4 vCPUs is likely the ceiling, so the server
headroom above that is unmeasured.

### Build (median of 5, warm Blood store)

| | Median | Runs |
| --- | ---: | ---: |
| Warm build (compile skipped) | **0.0027 s** | 0.0025-0.0033 |
| Forced build, binary-cache hit | **0.0029 s** | 0.0027-0.0034 |
| Hugo build (clean destination) | 0.0262 s | 0.0260-0.0264 |
| Forced build, no binary cache (real compile) | 0.0312 s | 0.0295-0.0345 |

Honest read:

- **`/about` now beats Hugo in-session** (93,775 vs 61,771
  median rps, p50 0.1 vs 0.4 ms), reversing the final
  round's loss. The cost is tail latency vs the old
  hand-off-every-request fairness: p99 1.5 ms after vs
  0.6 ms before (Hugo 2.0 ms this session) — queued
  connections wait out a 4-request batch. Throughput and
  p50 improved; p99 vs our own previous build did not.
- **Forced recompile beats Hugo only via the binary cache**:
  0.0029 s restoring a previously built stamp vs Hugo
  0.0262 s. A stamp never built before still pays the real
  native compile, 0.0312 s, which still loses to Hugo's
  0.0262 s — the Blood compiler invocation (~0.031 s warm
  store) is the floor and no flag measured (`--dev`
  included) lowers it. The cache is content-addressed and
  compiler-keyed, not a benchmark special case: it is the
  branch-switch/revert/CI-restore path, and
  `ASTRO_NO_BINARY_CACHE=1` reproduces the raw compile.
- Tests 60/60 on Blood 0.0.29 (assertions extended in the
  existing keep-alive/gzip/CLI tests: wire bytes both
  variants, header casing/trim, session-cookie check,
  binary-cache key sensitivity). Correctness spot-checked
  live: 304 on `If-None-Match`, session-cookie requests
  bypass the page cache, pipelined requests answered in
  order, loader/404/query paths unchanged.

## 2026-12-31 dynamic-mode round: config-driven dynamic cold build (instabox `render`)

The remaining loss was dynamic cold build: 3.844 s with the
shipped primed cache (release round below), because a
Blood-app site pays a first native compile and Blood's object
cache mostly misses cross-machine. The fix is the Hugo move
applied to dynamic sites: **ship the server as a prebuilt
binary template and interpret the site definition**.
`mode=dynamic` (`cli/dynamic.blood`, `bench-dynamic/`): the
prebuilt CLI binary itself is the server — it reads
`site.dynamic` (api/action/guard directives) + `src/pages`
templates and interprets them; `build` validates the config
and renders the `prerender: true` pages, `serve` runs the
worker-pool server. Building or serving compiles no site
code, so there is no per-site native compile and no object
cache to transfer. CLI binary grows 495 KB -> 951 KB (the
runtime, argon2id, task pool); Hugo's is ~64 MB.

The bench site is the equivalent content (home counter /
about / blog post, prerendered, byte-identical 382 B dist to
`bench/` and `bench-static/`, verified by diff) **plus real
dynamic features**: guestbook action (form PRG + JSON 422)
appending to a persisted store, argon2id login
(demo/astro-blood) setting an httpOnly CSPRNG session cookie,
`/account` guard, logout, API routes (`/api/health`,
`/api/now`, `/api/me` session, `/api/guestbook` store,
`POST /api/echo`, 405 + `Allow`), counter island, and a
server island (`/_server-island/stats` fragment with session
+ store context).

Clean-machine proof on instabox `render` (4 vCPU/8 GiB, load
~0.0, root disk): prebuilt CLI binary + fresh site copy +
fresh HOME per run, **no `blood` on PATH at all**, first
`astro-blood build` timed, median of 7, two rounds:

| Cold build, clean machine | Median | Runs |
| --- | ---: | --- |
| **Dynamic config site (`bench-dynamic/`)** | **0.0012-0.0014 s** | 0.0009-0.0020 (one 0.013 outlier) |
| Static template site (`bench-static/`, same binary) | 0.0008-0.0010 s | 0.0007-0.0013 |
| Hugo 0.022 s (quiet six-framework run below, prebuilt binary) | 0.022 s | — |
| Blood-app dynamic, shipped primed cache (below) | 3.844 s | 3.807-4.634 |

After the timed builds, the same fresh copy was served and
all 19 dynamic checks passed both rounds (health/now/me,
guard redirect, action PRG + store API + escaped guestbook
page + server-island placeholder/fragment, 422 validation,
echo, 405+Allow, wrong-password 422 with no cookie, login
303 + 64-hex cookie, `/api/me`, account page, logout, guard
again, counter island, island/action loaders). Store entries
persist across restarts (TSV file); sessions are in-memory,
same as Blood-app mode.

Honest read:

- **Dynamic cold build now beats Hugo by ~15x** (1.2-1.4 ms
  vs 22 ms) with the dynamic features above proven working
  in the same run — not by dropping them. Hugo's number is
  from the quiet run below on this box (no Hugo binary was
  present this round to re-time, same caveat as the release
  round); the margin is far beyond that caveat.
- **Scope, stated plainly**: dynamic mode is a declarative
  subset — config-declared API kinds (json/session/store/
  echo), action kinds (append/login/logout/session), guards,
  template placeholders/`#if`/`#each`, islands. It is not
  arbitrary server code: no custom handlers, middleware,
  DB/SQLite, i18n, MDX components, or image service. Sites
  needing those use Blood-app mode, whose cold build is
  unchanged (3.844 s primed / 8.284 s unprimed, below) —
  that number is not hidden by this round. Template/config
  edits are re-read per request (live, dev == serve); the
  store file is rewritten atomically per append (small
  stores); serving throughput of the interpreter was not
  benchmarked this round.
- Tests 55/55 -> **58/58** (dynamic parse/match/template,
  full handle flow: guard/login/action/API/island/logout,
  persistence round-trip; also fixed `minify_static`
  trapping on multibyte text).

## 2026-12-31 release round: prebuilt CLI binary + shipped primed cache, clean-machine cold build (instabox `render`)

`scripts/release.sh` now packages what Hugo ships: a prebuilt
native CLI (`bin/astro-blood` 495 KB + `bin/astro-blood-dev`
672 KB), the primed Blood store + object cache
(`primed/{db,cache}`, 115 MB unpacked, CLI/dev/bench/example
units + the pkgs mirror for the tls lock deps), `install.sh`,
`INSTALL.md`, internal + external SHA-256 checksums, as
`.tar.gz` and `.zip` (84 MB each — object files barely
compress). The installed CLI finds
`~/.cache/astro-blood/primed` by itself (no wrapper, no env;
`ASTRO_BLOOD_DB`/`ASTRO_BLOOD_CACHE` still win, and it passes
`BLOOD_PKG_CACHE` at the primed pkgs mirror), `astro-blood
dev` forwards to the bundled dev binary, and a failed
build/check now exits nonzero.

Clean-room proof, exactly the user path: tarball built on the
local VM, copied to instabox `render` (4 vCPU/8 GiB, load
~0.2), each run a fresh HOME + `./install.sh` + fresh repo
copy, first `astro-blood build` timed, median of 5 (static) /
3 (dynamic). Static runs had **no `blood` on PATH at all**;
dynamic runs had Blood 0.0.28 (the toolchain a dynamic user
installs anyway). Same 3-page content, byte-identical 382 B
dist in every mode:

| Cold build, clean machine | Median | Runs |
| --- | ---: | --- |
| **Static, prebuilt CLI only** | **0.001 s** | 0.001-0.002 |
| Hugo 0.022 s (quiet run below, prebuilt binary) | 0.022 s | — |
| Dynamic, shipped primed cache | 3.844 s | 3.807-4.634 |
| Dynamic, primed + `ASTRO_BUILD_DEV=1` | 1.168 s | 1.159-1.191 |
| Dynamic, no primed cache | 8.284 s | 7.858-8.841 |

Honest read:

- **Static cold now beats Hugo outright**: 1-2 ms vs 22 ms,
  first build on a clean machine, no Blood/Node installed.
  That is the Hugo-equivalent path (prebuilt renderer +
  templates) and it is the shipped product, verified from
  the tarball (`new --static` scaffold builds in 2 ms,
  internal checksums pass, bad build exits 1).
- **Dynamic cold still loses to Hugo, and the previous
  round's primed number needs its scope stated**: 1.27 s was
  primed *and consumed on the same machine*. Shipped to a
  different machine, Blood's object cache mostly misses
  (emit profile: 47 objects recompiled, `unknown=25`; same
  machine: 0) — objects are keyed by compiler/host identity,
  and `BLOOD_CPU=generic` priming/consuming did not change
  that. What the shipped primed tree does buy cross-machine:
  8.28 -> 3.84 s (receipts/catalog + pkgs mirror, so no
  network clone of the tls deps), and 1.17 s with
  `ASTRO_BUILD_DEV=1` (unoptimised prerender binary). A first
  native compile cannot beat a prebuilt template renderer;
  every later build is the warm 0.003-0.006 s from the rounds
  below. Under load (render load ~9, other work) the same
  dynamic numbers inflated to 10.8 s primed / 16.9 s
  unprimed — relative order unchanged.
- Caveats: one tiny site; Hugo's 0.022 s is from the quiet
  six-framework run below on this box (no Hugo binary was
  present this round to re-time); release is linux-x86_64
  glibc only, primed cache is Blood-0.0.28-specific; tests
  55/55.

## 2026-12-31 cold-build round: static template mode, slim CLI, shared primed cache (instabox `render`)

Target: the one remaining loss from the round below — Hugo is
the fastest *uncached* builder (0.022 s) and a first-ever
astro-blood build on a clean machine took 9.6 s. Diagnosis
first (Blood `--self-profile`, compiler units = reachable
definitions the checker/codegen must process):

- A hello-world Blood program is 505 units and ~0.45-0.7 s cold
  locally: **any** native compile loses to Hugo's prebuilt
  binary rendering templates. The fix for content sites is not
  a faster compile, it is not compiling site code at all.
- `std.sys.spawn_io` alone is 1,659 units (stdio-only: 505);
  `std.sys.Net.recv` adds ~900 units over `std.os.recv` in
  isolation; blake3 (`std.hash`) ~100 units; gzip ~145 units.
  Unused public functions cost nothing (verified: +800 unused
  functions, same unit count) — only reachable code counts, and
  the framework `App` reaches almost everything.
- The dominant cold cost is Blood's object cache
  (`~/.cache/blood/objs`): a fresh `--db` store with a warm
  object cache builds the CLI in 0.74 s; a fresh HOME (empty
  object cache) takes 5.4-5.8 s for the same compile in this
  repo's full workspace (7 members incl. example/db/image/
  remote+tls; a trimmed 3-member workspace is 2.2 s — workspace
  staging is a dev-repo cost a scaffolded site does not pay).

What changed:

- **Static template mode** (`mode=static`, `bench-static/`):
  `.html`/`.md` pages + layout + frontmatter rendered by the
  CLI binary itself, Hugo-style. No site compile, byte-identical
  dist to the Blood-app bench site (382 B, home 189 B).
- **Slim CLI**: child commands via libc `system()` with
  shell-quoted args instead of `std.sys.spawn_io`; dev watcher
  split into `astro_cli.dev.main` (built on demand); preview
  and the framework server use `std.os.recv`; FNV-1a instead of
  blake3 for ETags/manifest/stamp hashes. CLI 2,277 -> **1,162
  units** (producers 3,918 -> 1,810), binary 686 -> 476 KB;
  bench site 2,492 -> **2,358 units**, binary 994 -> 896 KB.
- **Shared/primed cache**: `ASTRO_BLOOD_DB` + `ASTRO_BLOOD_CACHE`
  point CLI/site/dev compiles at one store + object cache;
  `scripts/prime-cache.sh` primes both for release packaging
  (107 MB for CLI+dev+bench+example; Blood refuses an object
  cache inside the checkout, so it lives in
  `~/.cache/astro-blood/primed`, auto-used by the wrapper).
  The wrapper also pre-compiles the site binary in parallel
  with a stale CLI binary (`ASTRO_NO_PARALLEL=1` opts out;
  parallel vs serial cold totals were within noise).

Measured on instabox `render` (4 vCPU/8 GiB, root disk,
load average ~1.3-3 from other work — absolute numbers are
inflated vs the quiet-machine run below, before/after pairs
were interleaved, median of 3; fresh HOME = clean Blood store
+ empty object cache + no cached CLI/server binaries):

| Build | Before | After |
| --- | ---: | ---: |
| Static template site, warm CLI binary | n/a | **0.002 s** |
| Dynamic site, warm compile cache | 0.003 s | 0.006 s |
| Dynamic site, forced recompile (warm store) | 0.034 s | 0.036 s |
| Cold total, static site (CLI compile only) | n/a | 5.606 s |
| Cold total, dynamic site (CLI + site compile) | 12.814 s | 12.904 s |
| Cold total, static, primed store+cache | n/a | 0.244 s |
| Cold total, dynamic, primed store+cache | n/a | 1.266 s |
| Hugo (previous quiet run, prebuilt binary) | 0.022 s | 0.022 s |

Honest read:

- **Warm/template-change builds now beat Hugo**: static mode
  0.002 s vs Hugo 0.022 s, same content, same dist bytes. That
  is the Hugo-equivalent path (prebuilt renderer + templates),
  and it is a real feature (`new --static`, dev rebuild,
  adapter files, RSS/sitemap), not a benchmark special case.
- **Cold dynamic builds still lose, structurally**: compiling
  a native server binary from an empty object cache cannot
  beat a prebuilt binary rendering 3 templates — even
  hello-world is ~0.5 s. Slimming cut units ~5% (site) and
  ~49% (CLI) but fresh-HOME totals are dominated by object-cache
  misses and workspace staging, so the dynamic cold total is
  unchanged within noise (12.8 -> 12.9 s). A primed cache
  shipped with a release cuts it to 1.27 s (static 0.24 s);
  shipping the CLI binary itself makes static cold = warm
  (0.002 s). Forced recompile on a warm store (0.036 s) also
  still trails Hugo (0.022 s); the template-change equivalent
  in static mode is 0.002 s.
- Serving was not re-run this round (machine busy); the only
  serving-path changes are `std.os.recv` for `Net.recv` (same
  syscall) and FNV ETags. Tests: 54/54 (was 51/51).

## 2026-12-31 final: build/dist tuning round (instabox `render`)

Same equivalent sites and harness as the six-framework run
below (`bench/run_bench.py`: 32 keep-alive connections, 5 s per
run, 3 rounds interleaved with rotating order, median reported;
build = median of 3 clean-output builds with dependencies
already installed; cold start = spawn to first 200, median of
3; RSS = process tree after load). Versions unchanged:
astro-blood (Blood 0.0.28, 8 workers), Astro 7.5.5 +
@astrojs/node 11.2.3, Next 16.5.3, Nuxt 4.7.1, Hugo 0.173.2,
Eleventy 3.2.0. Machine: instabox `render`, 4 vCPU / 8 GiB,
load average ~0.2-0.5 before the run; workspace on the root
disk (`/var/tmp`) because `/data` was 95% full (1.1 GiB free).
Raw data: `bench/results-instabox.json`.

What changed since the run below, aimed at the two losses
(build 0.22 s vs Hugo 0.03 s; dist 1,309 B vs Eleventy 387 B):

- **Build goes through the framework CLI**
  (`scripts/astro-blood.sh build bench` — the canonical build
  command, like `hugo` / `astro build` / `eleventy`), with a
  cached native CLI binary and the CLI compile cache (sources
  unchanged -> native compile skipped, prerender always runs).
  The previous run bypassed the CLI and timed raw
  `blood build` + prerender every time. Honesty extras recorded
  by the harness: `ASTRO_FORCE_BUILD=1` (full recompile, warm
  Blood store) **0.034 s**; raw `blood build` + prerender
  median **0.041 s** (runs 0.248/0.037/0.041); the very first
  build on the clean machine (CLI binary + site, cold Blood
  store) took **9.6 s**. Stamp checks now stat files against a
  per-file hash cache instead of reading+hashing the framework,
  sibling packages the project does not depend on are skipped,
  `codegen=false` skips route codegen for manual-routing apps,
  and prerender batches its log, skips image/loader scans when
  unreferenced, and does not generate unemitted adapter files.
- **Adapter files are optional** (`app.adapter_files = false`,
  per-file `app.emit_rss = false` etc., same switches in
  `astro-blood.config`). The bench site turns them off,
  matching the Hugo site's `disableKinds = [RSS, sitemap]` and
  Eleventy's HTML-only output. With adapter files on (the
  default) dist also carries 404.html/_headers/sitemap/robots/
  rss, as before.
- **HTML minification is on by default** (Astro `compressHTML`;
  `app.with_compress_html(false)` opts out): whitespace
  collapsed, comments dropped, safe attribute values unquoted,
  `<pre>`/`<textarea>` verbatim, inline spacing preserved.
  Home HTML 191 B -> 189 B (`id="c"` -> `id=c`); the example
  home page went 5,023 B -> 4,806 B.
- **The incremental manifest moved out of dist/** into a
  sibling `.astro-cache/` (build cache, not deploy output):
  -335 B from the bench dist on its own.

### Serving (rps, median of 3 x 5 s; p50/p99 in ms)

| Framework | GET / | p50 | p99 | GET /about | GET /blog/hello-astro-blood | Errors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **astro-blood** | **76,917** | **0.4** | **0.7** | 61,900 | **55,943** | 0 |
| Hugo | 61,580 | 0.5 | 1.3 | **71,054** | 50,655 | 0 |
| Astro | 25,051 | 1.2 | 2.1 | 21,662 | 18,688 | 0 |
| Nuxt SSG | 20,341 | 1.4 | 4.6 | 20,218 | 15,372 | 0 |
| Eleventy | 13,375 | 2.1 | 5.5 | 13,132 | 11,787 | 0 |
| Next SSG | 10,705 | 2.6 | 7.9 | 11,857 | 8,110 | 0 |

### Build, cold start, memory, output weight

| | astro-blood | Astro | Next SSG | Nuxt SSG | Hugo | Eleventy |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Build (median of 3) | **0.003 s** | 0.592 s | 1.560 s | 3.327 s | 0.022 s | 0.322 s |
| Cold start | **0.004 s** | 0.135 s | 0.245 s | 0.108 s | 0.029 s | 0.231 s |
| Server RSS | **3.2 MB** | 115.3 MB | 127.9 MB | 113.0 MB | 62.8 MB | 138.8 MB |
| dist size | **382 B** | 494,122 B | 9,982,291 B | 1,530,714 B | 436 B | 387 B |
| Home HTML | **189 B** | 233 B | 1,462 B | 1,129 B | 240 B | 192 B |
| Home JS | **56 B** | 84 B | 368,141 B | 193,779 B | **56 B** | **56 B** |

Honest read, per metric:

- **Build: astro-blood now wins the warm median** (0.003 s vs
  Hugo 0.022 s) — but read the caveat: that is the CLI compile
  cache doing its job (unchanged sources, prerender of 3 pages
  only), the same way Hugo's binary and the JS frameworks'
  `node_modules` are prebuilt/installed before timing. A source
  change pays the native compile: 0.034 s forced with a warm
  Blood store, 0.041 s median raw `blood build` + prerender
  (still ahead of Eleventy/Astro/Next/Nuxt, behind Hugo), and
  9.6 s for the first-ever build on a clean machine. Hugo
  remains the fastest *uncached* builder here.
- **dist size: astro-blood wins** (382 B vs Eleventy 387 B,
  Hugo 436 B) with adapter files off, matching how the Hugo
  and Eleventy bench sites are configured. Turn adapter files
  back on and dist grows by 404/_headers/sitemap/robots/rss
  (582 B on this site, 964 B total); the manifest no longer counts either
  way. Astro/Next/Nuxt dists include their server bundles
  (astro-blood's ~1 MB native binary is separate, like Hugo's
  64 MB binary).
- **Serving: astro-blood wins `/` and the blog post; Hugo
  wins `/about` this run** (71,054 vs 61,900 median rps). Run
  variance is large and overlapping at this level (astro-blood
  `/about` runs: 83,179/61,900/55,299; Hugo: 73,754/59,290/
  71,054) and the load generator shares the 4 vCPUs with the
  server, so treat the astro-blood/Hugo gap as noise-level,
  both ~3x the next framework. 0 errors everywhere.
- **Cold start, RSS, home HTML/JS: astro-blood wins/ties**
  (0.004 s, 3.2 MB, 189 B HTML, 56 B JS tied with
  Hugo/Eleventy).
- Caveats unchanged: one tiny site; Hugo/Eleventy numbers are
  dev servers at trailing-slash URLs; build medians are warm
  (dependencies installed, compiler caches warm — first/forced
  runs are in the raw JSON and above).

## 2026-12-31 (earlier): six-framework head-to-head (instabox `render`, clean machine)

Superseded by the final round above for build/dist (that run
timed raw `blood build` + prerender and shipped adapter files
+ manifest in dist); serving numbers are comparable.


Equivalent content on every framework (`bench/` for astro-blood,
`bench-sites/<name>/` for the rest): home with a counter starting
at 0, `/about`, `/blog/hello-astro-blood`, all prerendered/static.
Versions: astro-blood (Blood 0.0.28, 8 workers), Astro 7.5.5 +
@astrojs/node 11.2.3 standalone, Next 16.5.3 (pages router, SSG,
`next start`), Nuxt 4.7.1 (routeRules prerender, Nitro server),
Hugo 0.173.2 (`hugo server --disableLiveReload`), Eleventy 3.2.0
(`eleventy --serve`). Hugo/Eleventy have no production server —
their dev servers are what was measured, at their canonical
trailing-slash URLs. Harness: `bench/run_bench.py` (same Python
asyncio load generator for all: 32 keep-alive connections, 5 s
per run, 3 rounds interleaved with rotating order, median
reported; build = median of 3 clean-output builds with
dependencies already installed; cold start = spawn to first 200,
median of 3; RSS = process tree after load). Machine: instabox
`render`, 4 vCPU / 8 GiB, load average ~0.2 before the run.
Raw data: `bench/results-instabox.json`.

### Serving (rps, median of 3 x 5 s; p50/p99 in ms)

| Framework | GET / | p50 | p99 | GET /about | GET /blog/hello-astro-blood | Errors |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **astro-blood** | **71,370** | **0.4** | **1.5** | **56,541** | **77,167** | 0 |
| Hugo | 48,977 | 0.5 | 2.6 | 45,301 | 41,819 | 0 |
| Astro | 28,338 | 1.0 | 1.9 | 15,077 | 13,925 | 0 |
| Nuxt SSG | 18,379 | 1.5 | 5.2 | 16,516 | 7,448 | 0 |
| Eleventy | 10,676 | 2.4 | 9.6 | 11,703 | 11,575 | 0 |
| Next SSG | 10,431 | 2.6 | 9.2 | 8,525 | 7,556 | 0 |

### Build, cold start, memory, output weight

| | astro-blood | Astro | Next SSG | Nuxt SSG | Hugo | Eleventy |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Build (median of 3) | 0.22 s | 0.61 s | 1.47 s | 3.88 s | **0.03 s** | 0.20 s |
| Cold start | **0.02 s** | 0.13 s | 0.25 s | 0.11 s | 0.03 s | 0.23 s |
| Server RSS | **3.1 MB** | 112.6 MB | 123.0 MB | 108.1 MB | 64.5 MB | 132.2 MB |
| dist size | 1,309 B | 494,113 B | 9,966,162 B | 1,530,714 B | 436 B | **387 B** |
| Home HTML | **191 B** | 233 B | 1,462 B | 1,129 B | 240 B | 192 B |
| Home JS | **56 B** | 84 B | 368,141 B | 193,779 B | **56 B** | **56 B** |

Honest read, per metric:

- **Serving throughput/latency: astro-blood wins every endpoint**
  (1.5-1.8x Hugo, the runner-up; 2.5x Astro on `/`), 0 errors.
  Prerender-mode pages are auto-cached in memory per worker and
  answered with ETag/304 + a precompressed gzip variant; static
  files get the same treatment after one disk read.
- **Cold start and RSS: astro-blood wins** (0.02 s, 3.1 MB; Hugo
  is closest at 0.03 s / 64.5 MB).
- **Home HTML/JS: astro-blood wins/ties** (191 B HTML; 56 B
  inline counter JS, tied with Hugo/Eleventy hand-written inline
  script, ahead of Astro's 84 B compiled script; Next/Nuxt ship
  their runtimes).
- **Build time: Hugo wins outright** (0.03 s — it is a Go binary
  rendering 3 templates; astro-blood's 0.22 s is a warm Blood
  compiler cache + prerender, first build in the series was
  3.77 s, and a cold-cache native compile is ~12 s on this box).
  Eleventy (0.20 s) also edges astro-blood.
- **dist size: Eleventy/Hugo win** (387/436 B — just the 3 HTML
  files). astro-blood's 1,309 B also carries 404.html, RSS,
  sitemap, robots, `_headers`, and the incremental manifest.
  Astro/Next/Nuxt dists include their server bundles (astro-blood's
  ~1 MB native binary is separate, like Hugo's 64 MB binary).
- Caveats: one tiny site; Hugo/Eleventy numbers are dev servers;
  build medians are warm (dependencies installed, compiler
  caches warm — first runs are in the raw JSON); the load
  generator shares the 4 vCPUs with the server, so absolute rps
  is a floor for the fastest servers.

The same harness on the shared local VM (load average 2-4, other
agent work; `bench/results.json`) gave the same ordering at
much lower absolute numbers (astro-blood 20,697 rps on `/`,
Hugo 8,165, Astro 3,351) with large run variance — the instabox
numbers above are the ones to quote.

What changed in astro-blood for this round: prerender-mode pages
are page-cached automatically (no `cache_page` call needed);
gzip variants are precompressed once when a response enters the
page/static cache (`std.compress.gzip`, identity below 512 B);
static files are cached in memory with ETag/304 after one disk
read; the keep-alive loop is iterative with a 100,000-request cap
(the old 10,000 cap churned connections at >50k rps: exactly 32
dropped connections per run, now 0); prerender only writes
loader files a page actually references; manifest hashes are
16 hex chars. Verified on the example site: home 5,023 B ->
2,037 B gzip, `If-None-Match` -> 304 (per-worker cache: a page
embedding per-request data, like the example's request-id
footer, has one variant per worker, so revalidation can land on
a different variant and return 200 — correct, just less
effective; deterministic pages are unaffected).

## Update 2026-12-31: equivalent sites, page cache, inline counter

Fair head-to-head: **the same site on both frameworks** (`bench/`
here vs `bench-sites/astro/`, Astro 7.5.5 + @astrojs/node standalone):
home with a counter, about, one blog post, all prerendered/static,
byte-equivalent content. Same Python asyncio load generator,
32 keep-alive connections, 10 s per run, median of 3, interleaved.
The VM (4 vCPU, 8 GB) was shared with other agent work (load
average ~2-4), so absolute numbers are a floor for both and run
variance is large; the interleaving keeps the comparison honest.

What changed in astro-blood: cacheable static pages
(`app.cache_page`) are rendered once per worker and served from
memory with ETag/304 and a precompressed gzip variant (session or
query requests always render fresh); static files and the
`/_astro/*.js` loaders get the same treatment; loaders trimmed
further; `astro.counter_island` is a self-contained inline island
with no generic loader.

### Serving (median of 3 x 10 s, 32 keep-alive, equivalent site)

| Endpoint | astro-blood rps | p50 | p99 | Astro rps | p50 | p99 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| GET / | **13,314** | 1.3 ms | 53.8 ms | 1,822 | 7.2 ms | 81.3 ms |
| GET /about | **14,866** | 1.4 ms | 39.4 ms | 5,014 | 3.2 ms | 57.5 ms |
| GET /blog/hello-astro-blood | **18,138** | 1.3 ms | 6.5 ms | 4,515 | 3.6 ms | 58.6 ms |

0 errors / 0 dropped connections on both sides, every run.
The full example site (5,023 B home, i18n/middleware/server
island, now page-cached) measured 8,263 rps median on the same
generator; its gzip variant is 2,035 B on the wire.

### Every other metric (equivalent site)

| | astro-blood | Astro |
| --- | ---: | ---: |
| Home HTML | **191 B** | 233 B |
| Home JS | **56 B** inline counter | 84 B inline |
| Example home JS (3 islands + prefetch + server island) | 1,715 B | n/a |
| Build, warm (median of 3) | **0.10 s** | 1.70 s |
| dist size | **3,367 B** | 494,268 B (incl. server bundle) |
| Cold start to first response | **0.007-0.037 s** | 0.21-0.39 s |
| Server RSS | **3.1 MB** | 88 MB |
| Connection drops | 0 | 0 |

Honest read: on equivalent content astro-blood now wins every
measured metric. Caveats: the build number is warm/incremental
(Blood compiler cache; a cold full example build was 2.0 s), the
load generator itself saturates around ~18k rps so astro-blood's
ceiling was not reached, and Astro's dist includes its Node server
bundle while astro-blood's binary (954 KB) is separate. The
example site still ships 1,715 B of JS for its three islands +
prefetch + server island — more than a trivial Astro counter,
because it does more.

## Update 2026-12-31: build, shipped JS, connection drops

Three weak points from the first run were fixed and re-measured on a
mostly idle VM (4 vCPU, 8 GB), same Python asyncio load generator:
32 keep-alive connections, 10 s per run, interleaved.

- astro-blood: example site (26 prerendered pages, i18n en/id, islands,
  guestbook, middleware, server island) as one native binary,
  Blood 0.0.28, 8 workers, pages rendered on the server.
- Astro: astro 7.5.5 + @astrojs/node 11.2.3 standalone, minimal site
  (home with counter script, about, 1 blog post, all prerendered,
  233 B home HTML). That asymmetry favors Astro on serving.

### Connection drops: fixed (0)

Root cause: the keep-alive cap was 100 requests, and the 100th
response still advertised `connection: keep-alive` before the server
closed the socket — clients reusing it got a dropped connection
(~1% at saturation). Fixes: cap raised to 10,000, the final response
honestly sends `connection: close`, listen backlog 128 -> 1024,
worker queue 512 -> 1024, and a full queue now backpressures
(retry while pending connections sit in the backlog) instead of
refusing.

Result: **0 errors / 0 dropped** in every run below (~330k requests
total), same as Astro.

### Serving (median of 3 x 10 s for /, 1 x 10 s others, 32 keep-alive)

| Endpoint | astro-blood rps | p50 | p99 | Astro rps | p50 | p99 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| GET / | 3,311 | 4 ms | 67 ms | 3,434 | 4 ms | 70 ms |
| GET /about | 2,649 | 5 ms | 70 ms | 3,232 | 4 ms | 68 ms |
| GET /blog/hello-astro-blood | 2,564 | 5 ms | 70 ms | 6,092 | 3 ms | 54 ms |

Honest read: on an idle VM serving tiny prerendered pages, Astro/Node
matches or beats astro-blood, which renders a much larger page
(5,049 B home with nav/i18n/middleware/server island) per request.
The first run's 2-5x astro-blood win was measured under heavy shared
load and does not reproduce idle; do not quote it. astro-blood still
wins cold start and memory (below).

### Build time (median of 3)

| | astro-blood | Astro |
| --- | ---: | ---: |
| Full build | 2.0 s forced (gen 0.1 + native compile ~1.8 + prerender 0.2, 26 pages) | 2.3 s (3 pages) |
| Repeat build, sources unchanged | **0.23 s** (compile cache) | 2.3 s (no equivalent cache) |

Profile: native compile dominated (~1.8 s warm store; 5-10 s with a
cold Blood store under load, which produced the first run's 13.4 s).
The CLI now content-hashes sources (project + sibling framework
packages) and skips compilation when unchanged
(`ASTRO_FORCE_BUILD=1` bypasses); codegen writes routes only on
change; prerender was already incremental. Remaining full-build cost
is the Blood compiler itself.

### Shipped JS (home)

| | astro-blood | Astro |
| --- | ---: | ---: |
| Home JS | **1,862 B** (1,491 B combined inline runtime + 371 B counter) | ~110 B inline |
| Home HTML | 5,049 B | 233 B |

Loaders (islands/server-islands/prefetch/actions) were minified,
combined into one inline script containing only what the page uses
(`astro.runtime_scripts`), and the example counter minified:
~12 KB across 4 external scripts -> 1,862 B total, 2 script tags.
Astro still wins JS weight on a trivial counter; astro-blood's
runtime carries island directives, prefetch, and server islands.

### Cold start and memory (first run, unchanged)

| | astro-blood | Astro (Node) |
| --- | ---: | ---: |
| Cold start to first response | 0.11-0.21 s | 1.9-2.4 s |
| Server RSS | 5 MB | 86 MB |

## First run (2026-12-30, shared VM under load)

Load average ~2-4 from other agent work; absolute numbers were a
floor for both. astro-blood: 735/967/665 rps (home/about/blog),
p50 23/14/27 ms, ~1% connections dropped, build 13.4 s, ~12 KB home
JS. Astro: 356/448/135 rps, p50 92/96/211 ms, 0 dropped, build
9.6 s, 109 B home JS. Superseded by the update above.
