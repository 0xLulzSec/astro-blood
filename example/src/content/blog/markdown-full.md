---
title: "Markdown, full GFM"
description: "Tables, task lists, highlighted code, footnotes — rendered server-side in Blood."
date: 2026-12-30
draft: false
---

# Markdown, full GFM

This post exercises the **full markdown renderer**: CommonMark core + GFM, with `inline code` protected from *markup* and raw HTML escaped by design.

## Feature table

| Feature | Status | Notes |
| :--- | :---: | ---: |
| Tables | done | alignment supported |
| Task lists | done | checkboxes disabled |
| Footnotes | done | linked both ways |

## Checklist

- [x] GFM tables
- [x] Syntax highlighting
  - [x] keywords, strings, comments, numbers
  - [ ] themes beyond CSS classes
- [x] CommonMark core (raw HTML escaped by design)

## Highlighted code

```blood
// guestbook insert, bound parameters only
pub fn sign(name: str) -> i64 {
    let message: str = "halo ${name}"
    db_insert(db, "guestbook", [("name", .Text(name))])
}
```

## Nested quote

> Outer quote.
> > Inner quote, rendered recursively.

1. Ordered lists work
2. With **inline markup**

A footnote reference[^1] and another[^db].

[^1]: Footnotes render at the end with back-links.
[^db]: The guestbook on this site persists in SQLite.
