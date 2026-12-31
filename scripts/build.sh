#!/bin/sh
# SSG build via the CLI (compile-cached: unchanged sources skip
# the native compile), then copy the server binary into dist/.
set -e
cd "$(dirname "$0")/.."
export PATH="$HOME/.blood/bin:$PATH"
scripts/astro-blood.sh build example
cp .astro-cache/astro-blood-server-example-main dist/astro-blood-example
echo "built dist/ (static site + native binary)"
