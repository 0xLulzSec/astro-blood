# Benchmark: astro-blood vs Astro

Measured 2026-12-30 on the development VM: 4 vCPU, 8 GB RAM, shared with
other agent work (load average ~2-4 during runs), so absolute numbers are a
floor for both sides. Same Python asyncio load generator for both: 32
keep-alive connections, 10 s per run, median of 3 interleaved runs.

- astro-blood: example site (27 prerendered pages, i18n en/id, islands,
  guestbook, middleware) as one native binary, Blood 0.0.28.
- Astro: astro 7.5.5 + @astrojs/node standalone, minimal equivalent site
  (home with counter island script, about, blog index + 1 markdown post,
  3 prerendered pages), Node v24.22.1.

The astro-blood site is larger and renders pages on the server; the Astro
site serves prerendered pages from the Node adapter. That asymmetry favors
Astro, and it still loses on serving.

## Server throughput / latency (median of 3 x 10 s, 32 keep-alive)

| Endpoint | astro-blood rps | p50 | p99 | Astro rps | p50 | p99 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| GET / | 735 | 23 ms | 157 ms | 356 | 92 ms | 384 ms |
| GET /about | 967 | 14 ms | 113 ms | 448 | 96 ms | 295 ms |
| GET /blog/hello-astro-blood | 665 | 27 ms | 170 ms | 135 | 211 ms | 596 ms |

astro-blood serves roughly 2-5x the requests at 3-8x lower median latency
on this VM. Honest caveat: astro-blood dropped 33-128 connections per
10 s run under this load (about 0.5-1% of requests, reconnected by the
generator); Astro dropped none. Connection handling under saturation is
astro-blood's weakest point here and needs work.

## Build time (median of 3)

| | astro-blood | Astro |
| --- | ---: | ---: |
| Full build | 13.4 s (native compile + prerender 27 pages) | 9.6 s (astro build, 3 pages) |

Astro wins build time, and with far fewer pages. astro-blood pays a native
compile on every build; incremental prerender (0 written / 40 skipped on
rerun) only skips page writes, not compilation.

## Output size and shipped JS

| | astro-blood | Astro |
| --- | ---: | ---: |
| dist/ | 220 KB (27 pages) | 552 KB (3 pages + server bundle) |
| Deployable | 5.9 MB native binary (includes SQLite/image/TLS) | dist + node_modules (~196 packages) + Node runtime |
| Home HTML | 3,683 B, 4 external scripts (islands/server-islands/prefetch/counter, ~12 KB total) | 701 B, 109 B inline JS |
| About HTML | 1,436 B, 1 script (prefetch opt-in) | 322 B, 0 JS |

Astro wins shipped JS and HTML weight on equivalent simple pages: its
counter is 109 B inline, astro-blood's island system ships loader scripts.
astro-blood wins total deployable size and needs no runtime.

## Cold start and memory

| | astro-blood | Astro (Node) |
| --- | ---: | ---: |
| Cold start to first response | 0.11-0.21 s | 1.9-2.4 s |
| Server RSS | 5 MB | 86 MB |

## Summary

astro-blood wins serving throughput, latency, cold start, memory, and
deployable size. Astro wins build time, shipped JS/HTML weight, and
connection stability under saturation (0 dropped vs ~1%). Absolute numbers
will be much higher for both on an idle machine; re-run before quoting.
