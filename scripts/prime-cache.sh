#!/bin/sh
# Prime a shared Blood store + object cache for release
# packaging into ${ASTRO_BLOOD_PRIMED:-~/.cache/astro-blood/primed}
# ({db,cache} subdirs). Blood refuses an object cache inside the
# checkout, so the primed tree must live outside it: ship it with
# the release, extract it there, and point ASTRO_BLOOD_DB /
# ASTRO_BLOOD_CACHE at it (the wrapper also auto-uses that
# default location when present; the prebuilt CLI binary does
# the same by itself). Measured honestly (BENCHMARK.md release
# round): primed on the SAME machine, a cold dynamic build is
# ~0.6-1.3 s; shipped to a DIFFERENT machine the object cache
# mostly misses (Blood keys objects by compiler/host identity,
# 47 objects recompiled) and the primed tree only cuts the
# first build ~17 s -> ~11 s, plus it carries the pkgs mirror
# so the tls lock deps need no network. Static-mode cold builds
# need none of this: the prebuilt CLI renders templates in
# ~1-3 ms. Cache is Blood-version and platform specific: prime
# per release/platform, never commit it.
set -e
cd "$(dirname "$0")/.."
ROOT=$(pwd)
BLOOD=${BLOOD:-blood}
PRIMED=${ASTRO_BLOOD_PRIMED:-$HOME/.cache/astro-blood/primed}
mkdir -p "$PRIMED/db" "$PRIMED/cache"
# Blood refuses a store dir writable by group/others.
chmod 700 "$PRIMED" "$PRIMED/db" "$PRIMED/cache"
export XDG_CACHE_HOME=$PRIMED/cache
for entry in astro_cli.main astro_cli.dev.main bench.main example.main; do
    echo "priming $entry"
    $BLOOD --db "$PRIMED/db" build "$entry" -o "$PRIMED/${entry}.bin" >/dev/null
done
rm -f "$PRIMED"/*.bin
du -sh "$PRIMED"
echo "primed store+cache in $PRIMED"
echo "use: ASTRO_BLOOD_DB=$PRIMED/db ASTRO_BLOOD_CACHE=$PRIMED/cache scripts/astro-blood.sh build <site>"
