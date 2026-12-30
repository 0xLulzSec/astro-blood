#!/bin/sh
# astro-blood CLI wrapper: scripts/astro-blood.sh dev|build|preview|check|gen|new
set -e
cd "$(dirname "$0")/.."
exec ${BLOOD:-blood} run astro_cli.main -- "$@"
