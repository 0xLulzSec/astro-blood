#!/bin/sh
# astro-blood CLI wrapper: scripts/astro-blood.sh dev|build|preview|check|gen|new
# Uses cached native CLI binaries (.astro-cache/astro-blood-cli,
# rebuilt when cli/main.blood or cli/static.blood changes;
# .astro-cache/astro-blood-dev for `dev`, whose watcher needs
# std.sys.Process/Signals and is split out so the everyday CLI
# stays cheap to cold-compile). Falls back to `blood run` when a
# binary cannot be built. ASTRO_BLOOD_CLI=/path overrides the
# main CLI binary. ASTRO_BLOOD_DB=/path points every compile at
# one shared Blood store (CLI, site, dev), so units compiled
# once are reused by all — ship a primed store with a release
# and a cold machine behaves like Hugo's prebuilt binary.
#
# Cold dynamic build: when the CLI binary is stale, the site
# binary is pre-compiled in parallel with the CLI (same shared
# store; the CLI then accepts it via its make-style mtime cache
# check). ASTRO_NO_PARALLEL=1 disables that: on a truly cold
# machine (empty Blood object cache) parallel compiles duplicate
# LLVM work for shared std units and can be slower than serial
# reuse. Static-mode builds compile nothing but the CLI itself.
# ASTRO_BLOOD_CACHE=/path sets XDG_CACHE_HOME for blood, i.e.
# where its object cache lives — the dominant cold-build cost.
# A primed cache shipped with a release (scripts/prime-cache.sh,
# extracted to ~/.cache/astro-blood/primed) is picked up
# automatically; Blood refuses an object cache inside the
# checkout, so it cannot live in .astro-cache/.
set -e
cd "$(dirname "$0")/.."
ROOT=$(pwd)
BLOOD=${BLOOD:-blood}
if [ -z "$ASTRO_BLOOD_DB" ] && [ -d "$HOME/.cache/astro-blood/primed/db" ]; then
    ASTRO_BLOOD_DB=$HOME/.cache/astro-blood/primed/db
    export ASTRO_BLOOD_DB
fi
# No word-splitting: --db value stays one argument even with spaces.
blood() {
    if [ -n "$ASTRO_BLOOD_DB" ]; then
        "$BLOOD" --db "$ASTRO_BLOOD_DB" "$@"
    else
        "$BLOOD" "$@"
    fi
}
if [ -n "$ASTRO_BLOOD_CACHE" ]; then
    XDG_CACHE_HOME=$ASTRO_BLOOD_CACHE
    export XDG_CACHE_HOME
elif [ -d "$HOME/.cache/astro-blood/primed/cache" ]; then
    XDG_CACHE_HOME=$HOME/.cache/astro-blood/primed/cache
    export XDG_CACHE_HOME
fi

build_bin() {
    # $1 entry, $2 output; returns non-zero on failure
    mkdir -p .astro-cache
    blood build "$1" -o "$2" >/dev/null 2>&1
}

stale() {
    # $1 binary, rest: sources that must not be newer
    bin=$1; shift
    [ -x "$bin" ] || return 0
    for src in "$@"; do
        [ "$src" -nt "$bin" ] && return 0
    done
    return 1
}

cmd=${1:-help}
dir=${2:-.}

if [ "$cmd" = "dev" ]; then
    BIN=.astro-cache/astro-blood-dev
    if stale "$BIN" cli/dev.blood cli/main.blood cli/static.blood cli/dynamic.blood workspace.blood; then
        if build_bin astro_cli.dev.main "$BIN"; then
            :
        else
            # shellcheck disable=SC2086
            blood run astro_cli.dev.main -- "$dir"
            exit $?
        fi
    fi
    exec "$BIN" "$dir"
fi

if [ -n "$ASTRO_BLOOD_CLI" ]; then
    exec "$ASTRO_BLOOD_CLI" "$@"
fi

BIN=.astro-cache/astro-blood-cli
if stale "$BIN" cli/main.blood cli/static.blood cli/dynamic.blood workspace.blood; then
    site_pid=""
    if [ "$cmd" = "build" ] && [ -z "$ASTRO_NO_PARALLEL" ]; then
        # Pre-compile the site binary in parallel (dynamic mode
        # only; static mode has nothing to compile).
        cfg="$dir/astro-blood.config"
        mode=$(sed -n 's/^mode=//p' "$cfg" 2>/dev/null | head -1)
        if [ "$mode" != "static" ] && [ "$mode" != "dynamic" ]; then
            entry=$(sed -n 's/^entry=//p' "$cfg" 2>/dev/null | head -1)
            run_dir=$(sed -n 's/^run_dir=//p' "$cfg" 2>/dev/null | head -1)
            entry=${entry:-app.main}
            run_dir=${run_dir:-.}
            case "$run_dir" in
                /*) run_full=$run_dir ;;
                .)  run_full=$ROOT/$dir ;;
                *)  run_full=$ROOT/$dir/$run_dir ;;
            esac
            slug=$(printf '%s' "$entry" | tr './' '--')
            mkdir -p "$run_full/.astro-cache"
            (
                cd "$run_full" &&
                # shellcheck disable=SC2086
                blood build "$entry" \
                    -o "$run_full/.astro-cache/astro-blood-server-$slug" \
                    >/dev/null 2>&1
            ) &
            site_pid=$!
        fi
    fi
    ok=1
    build_bin astro_cli.main "$BIN" || ok=0
    if [ -n "$site_pid" ]; then
        wait "$site_pid" || true
    fi
    if [ "$ok" = "0" ]; then
        # shellcheck disable=SC2086
        blood run astro_cli.main -- "$@"
        exit $?
    fi
fi
exec "$BIN" "$@"
