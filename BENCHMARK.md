# Benchmark: astro-blood vs Astro, Next, Nuxt, Hugo, Eleventy

## 2026-12-31: six-framework head-to-head (instabox `render`, clean machine)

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
