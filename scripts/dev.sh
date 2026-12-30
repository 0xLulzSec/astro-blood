#!/bin/sh
# Dev server for the example site (PORT env, default 4321).
set -e
cd "$(dirname "$0")/.."
exec blood run example.main
