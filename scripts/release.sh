#!/bin/sh
# Build a release package: prebuilt CLI binaries + primed cache.
#
#   scripts/release.sh [version]
#
# Produces in ${ASTRO_BLOOD_RELEASE_DIR:-dist-release}/:
#   astro-blood-v<version>-<os>-<arch>.tar.gz
#   astro-blood-v<version>-<os>-<arch>.zip
#   SHA256SUMS            (checksums of the two archives)
# Each archive contains bin/astro-blood + bin/astro-blood-dev
# (native release binaries), primed/{db,cache} (Blood store +
# object cache primed for CLI/dev/bench/example units, see
# scripts/prime-cache.sh), install.sh, INSTALL.md, LICENSE,
# VERSION and an internal SHA256SUMS over every file.
#
# Why ship a cache: Hugo is fast cold because its binary is
# prebuilt. Static- and dynamic-mode astro-blood get the same
# deal from the prebuilt CLI alone (no site compile, no Blood
# needed; dynamic mode interprets site.dynamic in the binary).
# A Blood-app build still compiles the site with `blood`,
# and from an empty object cache that compile is ~13 s; the
# primed cache cuts the first build to ~1.3 s (BENCHMARK.md).
# The cache is Blood-version and platform specific: build the
# release on/for each target, never commit dist-release/.
set -eu
cd "$(dirname "$0")/.."
ROOT=$(pwd)
BLOOD=${BLOOD:-blood}

VERSION=${1:-$(sed -n 's/.*version: "\([^"]*\)".*/\1/p' cli/package.blood | head -1)}
[ -n "$VERSION" ] || { echo "no version (pass one: scripts/release.sh 1.2.1)" >&2; exit 1; }
OS=$(uname -s | tr '[:upper:]' '[:lower:]')
case "$(uname -m)" in
    x86_64|amd64) ARCH=x86_64 ;;
    aarch64|arm64) ARCH=arm64 ;;
    *) ARCH=$(uname -m) ;;
esac
NAME="astro-blood-v${VERSION}-${OS}-${ARCH}"
OUT=${ASTRO_BLOOD_RELEASE_DIR:-$ROOT/dist-release}
case "$OUT" in /*) ;; *) OUT=$ROOT/$OUT ;; esac
STAGE=$OUT/$NAME

echo "release $NAME (blood: $($BLOOD --version))"
rm -rf "$STAGE"
mkdir -p "$STAGE/bin" "$STAGE/primed"

echo "building bin/astro-blood"
$BLOOD build astro_cli.main -o "$STAGE/bin/astro-blood"
echo "building bin/astro-blood-dev"
$BLOOD build astro_cli.dev.main -o "$STAGE/bin/astro-blood-dev"
chmod +x "$STAGE/bin/astro-blood" "$STAGE/bin/astro-blood-dev"

echo "priming cache (CLI + dev + bench + example units)"
# Blood refuses an object cache inside the checkout, so prime
# into a temp dir outside it and copy the result into staging.
PRIME_TMP=$(mktemp -d "${TMPDIR:-/tmp}/astro-blood-primed.XXXXXX")
trap 'rm -rf "$PRIME_TMP"' EXIT
ASTRO_BLOOD_PRIMED="$PRIME_TMP/primed" BLOOD="$BLOOD" scripts/prime-cache.sh
cp -R "$PRIME_TMP/primed/db" "$PRIME_TMP/primed/cache" "$STAGE/primed/"
chmod 700 "$STAGE/primed" "$STAGE/primed/db" "$STAGE/primed/cache"
rm -rf "$PRIME_TMP"
trap - EXIT

cp scripts/install.sh "$STAGE/install.sh"
chmod +x "$STAGE/install.sh"
cp LICENSE "$STAGE/LICENSE"
{
    echo "astro-blood $VERSION"
    echo "platform: $OS-$ARCH"
    echo "blood: $($BLOOD --version)"
} > "$STAGE/VERSION"

cat > "$STAGE/INSTALL.md" <<EOF
# astro-blood v$VERSION ($OS-$ARCH) — prebuilt CLI + primed cache

## Verify + install

\`\`\`sh
sha256sum -c SHA256SUMS   # next to the downloaded archive
tar -xzf $NAME.tar.gz     # or: unzip $NAME.zip
cd $NAME
./install.sh              # binaries -> ~/.local/bin,
                          # primed cache -> ~/.cache/astro-blood/primed
\`\`\`

\`ASTRO_BLOOD_PREFIX\` / \`ASTRO_BLOOD_PRIMED\` override the install
locations. The CLI finds the primed cache by itself; explicit
\`ASTRO_BLOOD_DB\` / \`ASTRO_BLOOD_CACHE\` env vars still win.

## What needs what

- **Static sites** (\`mode=static\`), **dynamic config sites**
  (\`mode=dynamic\`: sessions/actions/API/islands interpreted
  from \`site.dynamic\` + templates by this binary, \`serve\`),
  \`preview\`, \`check\`, \`new --static/--dynamic\`: just the
  prebuilt \`astro-blood\` binary. No Blood, no Node, nothing
  to compile — first build on a clean machine is the binary
  rendering templates, Hugo-style (see BENCHMARK.md).
- **Blood-app sites** (\`build\` / \`dev\`): also need
  Blood 0.0.29 (\`blood\`) on PATH to compile the site. The
  shipped primed store + object cache carries the package
  mirror (no network for the tls lock deps) and cuts the
  first build on a clean machine from ~17 s to ~11 s
  measured; Blood keys cached objects by compiler/host
  identity, so a shipped cache cannot make a first native
  compile Hugo-fast (see BENCHMARK.md in the repo).
  \`ASTRO_BUILD_DEV=1 astro-blood build\` compiles
  unoptimised and roughly quarters that first build.
  \`astro-blood dev\` forwards to the bundled
  \`astro-blood-dev\` watcher binary.

## Caveats

- Binaries are native $OS-$ARCH (glibc Linux for the linux
  build); the primed cache is specific to this Blood version
  and platform — do not reuse it across Blood upgrades,
  reinstall from the matching release instead.
- Uninstall: delete \`~/.local/bin/astro-blood*\` and
  \`~/.cache/astro-blood/primed\`.
EOF

echo "checksumming files"
(cd "$STAGE" && find . -type f ! -name SHA256SUMS | LC_ALL=C sort \
    | xargs sha256sum > SHA256SUMS)

echo "packing $NAME.tar.gz"
(cd "$OUT" && tar --sort=name --owner=0 --group=0 --numeric-owner \
    -cf - "$NAME" | gzip -n > "$NAME.tar.gz")
echo "packing $NAME.zip"
rm -f "$OUT/$NAME.zip"
if command -v zip >/dev/null 2>&1; then
    (cd "$OUT" && zip -qr "$NAME.zip" "$NAME")
else
    (cd "$OUT" && python3 -m zipfile -c "$NAME.zip" "$NAME")
fi
(cd "$OUT" && sha256sum "$NAME.tar.gz" "$NAME.zip" > SHA256SUMS)

if [ -z "${ASTRO_BLOOD_RELEASE_KEEP:-}" ]; then
    rm -rf "$STAGE"
fi
ls -lh "$OUT/$NAME.tar.gz" "$OUT/$NAME.zip" "$OUT/SHA256SUMS"
cat "$OUT/SHA256SUMS"
