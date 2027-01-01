# Security Policy

`astro-blood` — Astro-style web framework in pure Blood: SSR/SSG,
islands, content collections (CommonMark/MDX), actions, sessions,
SQLite, image service and a concurrent HTTP server, with no Node
runtime.

Blood is early pre-alpha, and this project inherits that reality,
including Blood's unaudited upstream cryptography and TLS stack.
Nothing here is audited or certified. Do not treat a green test
or lint result as a security audit of your own site.

## Reporting a vulnerability

**Do not open a public issue for a security vulnerability.**

Report it privately. If this repository's GitHub private
vulnerability reporting form is enabled (Security tab → Report a
vulnerability), use it. Otherwise use the private contact below.

> Private security contact: **anonymous@rebirth666.com**

A useful report includes:

- the exact version/commit, and the Blood toolchain version
  (`blood --version`);
- the affected component (server, markdown/MDX, sessions,
  actions, DB, image service, remote content, CLI modes) and the
  security property that fails;
- a minimal reproduction: code, configuration, and steps;
- the impact you observed, and the conditions needed to trigger it.

Please do not include real credentials, tokens, or private data
from third parties. Redact secrets and use synthetic values.

## Responsible disclosure

- Coordinated-disclosure window: **90 days** from the private
  report, or until a fix is released, whichever comes first. If a
  fix needs longer, maintainers will say so in the private thread
  and agree a new date with the reporter.
- Do not access, modify, or exfiltrate data that is not yours
  while testing. Test against your own installation and your own
  data.
- Do not run denial-of-service tests against infrastructure you
  do not own.
- Good-faith reporters are credited in the advisory and
  changelog, unless they ask not to be named.
- There is currently **no paid bug-bounty program**.

## What to expect from maintainers

Targets for an independently maintained project, not an SLA:

| Step | Target |
|---|---|
| Acknowledge a private report | within 7 days |
| Confirm or dispute the issue, with reasoning | within 14 days |
| Fix released, or a dated plan shared with the reporter | within 90 days |
| Public advisory with the fix | together with the fixed release |

## Supported versions

| Scope | Supported |
|---|---|
| This project | The **latest released version**, on the Blood toolchain version stated in its release notes. |
| Older releases | **Not supported.** Security fixes land in a new release; upgrade to the latest. |
| Unreleased branches and forks | Not supported. |
| Blood itself | Upstream — report toolchain vulnerabilities to the Blood project. |

## Declared surface

- Markdown/MDX is rendered escape-by-default: raw HTML in
  markdown is escaped, link/image URLs are allowlisted, MDX
  imports never load code, and MDX expressions are evaluated by a
  safe subset evaluator that rejects function calls and unknown
  identifiers.
- Sessions use CSPRNG tokens; the persistent session file stores
  only SHA-256 token hashes, never raw tokens. Keep it in a
  private directory: it holds session data values.
- `astro-db` binds SQLite through an FFI shim; queries use bound
  parameters. `sqlite3.c` is fetched by `scripts/fetch-sqlite.sh`
  and is not committed.
- `astro-image` decodes PNG/JPEG/BMP via stb; treat image inputs
  as untrusted.
- `astro-remote` fetches remote JSON over http/https (Blood TLS,
  pre-alpha/unaudited); proxy DNS answers are validated
  all-or-nothing and CONNECT targets the validated IP literal.
- The server speaks plain HTTP/1.1; terminate TLS in front of it
  (see `deploy/`) for anything beyond loopback.

Anything beyond this declared surface is a defect; report it as
above.

## Scope

In scope: this project's code and its published release
artifacts. Out of scope: the Blood toolchain itself (report
upstream), third-party services this project merely connects to,
and vulnerabilities that require an attacker to already control
the machine, the deployment environment, or the application's own
secrets. When in doubt, report privately and let maintainers
triage.
