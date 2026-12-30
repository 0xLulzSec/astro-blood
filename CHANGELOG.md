# Changelog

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
