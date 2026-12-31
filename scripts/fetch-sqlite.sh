#!/bin/sh
# Fetch the vendored SQLite amalgamation (public domain) used by astro-db.
# The 8.9 MB sqlite3.c is not committed; this script downloads the official
# amalgamation and verifies BOTH files against pinned checksums in the
# staging directory before anything is copied into the tree. Any mismatch
# aborts (set -e) with the destination untouched.
set -eu
cd "$(dirname "$0")/.."
DEST="astro-db/vendor"
EXPECTED_C="e3f5d6901e7492af4a1fc8c4d745cae84c264942524c3fbfc02b82a5ca8818c8"
EXPECTED_H="abd1514e0351f79393d1be882830afdb40a8099e8257f311f0bfdf8486f11bea"
if [ -f "$DEST/sqlite3.c" ] && [ -f "$DEST/sqlite3.h" ] \
  && echo "$EXPECTED_C  $DEST/sqlite3.c" | sha256sum -c - >/dev/null 2>&1 \
  && echo "$EXPECTED_H  $DEST/sqlite3.h" | sha256sum -c - >/dev/null 2>&1; then
  echo "sqlite3.c and sqlite3.h already present and verified."
  exit 0
fi
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
URL="https://sqlite.org/2025/sqlite-amalgamation-3500400.zip"
echo "Downloading $URL"
curl -fsSL "$URL" -o "$TMP/sqlite.zip"
cd "$TMP" && unzip -q sqlite.zip && cd - >/dev/null
STAGE="$TMP/sqlite-amalgamation-3500400"
# Verify in staging first: nothing reaches $DEST unless both match.
echo "$EXPECTED_C  $STAGE/sqlite3.c" | sha256sum -c -
echo "$EXPECTED_H  $STAGE/sqlite3.h" | sha256sum -c -
mkdir -p "$DEST"
cp "$STAGE/sqlite3.c" "$DEST/sqlite3.c"
cp "$STAGE/sqlite3.h" "$DEST/sqlite3.h"
echo "$EXPECTED_C  $DEST/sqlite3.c" | sha256sum -c -
echo "$EXPECTED_H  $DEST/sqlite3.h" | sha256sum -c -
echo "SQLite amalgamation installed in $DEST (public domain)."
