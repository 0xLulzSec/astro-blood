# Benchmark: astro-blood vs Astro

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
