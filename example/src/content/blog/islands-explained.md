---
title: "Islands, explained"
description: "Only the interactive parts of a page hydrate; the rest stays static HTML."
date: 2026-12-29
draft: false
---

# Islands, explained

Most of a content page never needs JavaScript. An *island* is the exception: a small interactive component with its own hydration directive.

## Directives

- `client:load` — hydrate immediately
- `client:visible` — hydrate when scrolled into view
- `client:idle` — hydrate when the browser is idle

```blood
astro.island_visible("clock", "{}", fallback)
```
