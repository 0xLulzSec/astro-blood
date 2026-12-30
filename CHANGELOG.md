# Changelog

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
