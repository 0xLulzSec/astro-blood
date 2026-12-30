#!/bin/sh
# SSG build: prerender the example site to dist/ and compile the
# native server binary to dist/astro-blood-example.
set -e
cd "$(dirname "$0")/.."
${BLOOD:-blood} build example.main -o /tmp/astro-blood-example
PRERENDER=1 /tmp/astro-blood-example
cp /tmp/astro-blood-example dist/astro-blood-example
echo "built dist/ (static site + native binary)"
