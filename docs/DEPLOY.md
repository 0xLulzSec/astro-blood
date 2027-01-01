# Deploying astro-blood

## Static adapter (Cloudflare Pages / Netlify / GitHub Pages)

```sh
scripts/gen.sh        # regenerate routes from src/pages/**
scripts/build.sh      # prerender dist/ + compile the native binary
```

`dist/` is a complete static site: every route as `index.html`
(HTML minified by default; `compress_html=false` in
`astro-blood.config` opts out), public assets, referenced
loaders, plus adapter files — `404.html`, `_headers` (security +
immutable asset caching; honored by Cloudflare Pages and
Netlify), `sitemap.xml`, `robots.txt`, and `rss.xml` (set
`app.site_url` for absolute sitemap URLs). Adapter files are
optional: `adapter_files=false` writes none, `emit_rss=false`
etc. drop individual files. The incremental manifest lives in a
sibling `.astro-cache/` directory, not in `dist/`.

- **Cloudflare Pages**: connect the repo, build command
  `scripts/build.sh`, output directory `dist` — or upload `dist/`
  directly with `wrangler pages deploy dist`.
- **Netlify**: publish directory `dist`, build command
  `scripts/build.sh`.
- **GitHub Pages**: publish the contents of `dist/` (the `_headers`
  file is ignored there; everything else works).

## Server adapter (VPS)

The same project compiles to one native binary that serves the
site itself:

```sh
blood build example.main -o astro-blood-example
scp astro-blood-example deploy/astro-blood.service deploy/nginx.conf user@vps:/tmp/
```

On the VPS: install the binary to `/opt/astro-blood/`, the unit to
`/etc/systemd/system/astro-blood.service`, adapt `deploy/nginx.conf`
to your domain (TLS via certbot), then:

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now astro-blood
sudo nginx -t && sudo systemctl reload nginx
curl -s http://127.0.0.1:4321/ | head
```

The built-in server is a concurrent worker pool (`WORKERS` env,
default 8) with HTTP/1.1 keep-alive; sessions persist via the session file (hashed tokens; see README Sessions), action state is in-memory
and shared across workers but reset on restart. It does not
terminate TLS — nginx in front (as above) handles that. For
mostly-static sites the static adapter + any static host is still
the simplest deploy.
