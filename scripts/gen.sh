#!/bin/sh
# Regenerate example/routes.gen.blood from example/src/pages/**.
set -e
cd "$(dirname "$0")/.."
exec ${BLOOD:-blood} run astro_cli.main
