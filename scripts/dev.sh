#!/bin/sh
# Dev server for the example site (PORT env, default 4321).
set -e
cd "$(dirname "$0")/.."
ASTRO_DEV=1 exec ${BLOOD:-blood} run example.main
