#!/bin/sh
# Install an extracted astro-blood release tarball:
#   ./install.sh
# Copies the prebuilt CLI binaries to ${ASTRO_BLOOD_PREFIX:-~/.local}/bin
# and the primed Blood store + object cache to
# ${ASTRO_BLOOD_PRIMED:-~/.cache/astro-blood/primed}, where the CLI
# binary finds it by itself (no wrapper, no env vars). Re-running
# replaces the previous primed cache (it is version-specific).
set -eu
SRC=$(cd "$(dirname "$0")" && pwd)
PREFIX=${ASTRO_BLOOD_PREFIX:-$HOME/.local}
PRIMED_DEST=${ASTRO_BLOOD_PRIMED:-$HOME/.cache/astro-blood/primed}

mkdir -p "$PREFIX/bin"
cp "$SRC/bin/astro-blood" "$SRC/bin/astro-blood-dev" "$PREFIX/bin/"
chmod +x "$PREFIX/bin/astro-blood" "$PREFIX/bin/astro-blood-dev"
echo "installed: $PREFIX/bin/astro-blood, $PREFIX/bin/astro-blood-dev"

if [ -d "$SRC/primed/db" ]; then
    case "$PRIMED_DEST" in
        */primed) ;;
        *) echo "refusing primed dest not ending in /primed: $PRIMED_DEST" >&2; exit 1 ;;
    esac
    mkdir -p "$(dirname "$PRIMED_DEST")"
    rm -rf "$PRIMED_DEST"
    cp -R "$SRC/primed" "$PRIMED_DEST"
    # Blood refuses store/pkg-cache dirs writable by group/others
    # (tar extraction under a loose umask can re-add group write).
    chmod -R go-w,g-s "$PRIMED_DEST"
    chmod 700 "$PRIMED_DEST" "$PRIMED_DEST/db" "$PRIMED_DEST/cache"
    echo "installed: primed Blood cache -> $PRIMED_DEST"
fi

case ":$PATH:" in
    *":$PREFIX/bin:"*) ;;
    *) echo "note: add $PREFIX/bin to your PATH" ;;
esac
echo "static (mode=static) and dynamic (mode=dynamic: sessions/actions/API"
echo "interpreted by this binary) sites need no Blood; Blood-app sites do."
echo "try: astro-blood new my-site --dynamic && astro-blood serve my-site"
