#!/usr/bin/env bash
# Create a single source tarball of the committed all-in-one branch:
#   dist/shairdisplay-all-in-one-<version>.tar.gz
# (contains ShairDisplay + vendor/shairport-sync + vendor/nqptp + patches + docs)
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/VERSION")"
OUT_DIR="${OUT_DIR:-$ROOT_DIR/dist}"
OUT="$OUT_DIR/shairdisplay-all-in-one-${VERSION}.tar.gz"
mkdir -p "$OUT_DIR"

if [ -n "$(git -C "$ROOT_DIR" status --porcelain)" ]; then
  echo "WARN: working tree has uncommitted changes — the tarball is created from HEAD only." >&2
fi
git -C "$ROOT_DIR" archive --format=tar.gz \
  --prefix="shairdisplay-all-in-one-${VERSION}/" -o "$OUT" HEAD
echo "Built: $OUT ($(du -h "$OUT" | cut -f1))"
