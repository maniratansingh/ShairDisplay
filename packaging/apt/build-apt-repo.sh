#!/usr/bin/env bash
# ========================================================
# Build a static Debian/apt repository from built .deb files.
#
# Layout produced under dist/apt-repo/:
#   pool/main/s/shairdisplay-all-in-one/*.deb
#   dists/stable/main/binary-<arch>/Packages
#   dists/stable/main/binary-<arch>/Packages.gz
#   dists/stable/Release
#
# Usage: packaging/apt/build-apt-repo.sh [extra .deb files...]
#        (with no arguments, every dist/shairdisplay-all-in-one_*_<arch>.deb is added)
# ========================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
ARCH="${ARCH:-$(dpkg --print-architecture)}"
REPO_DIR="${REPO_DIR:-$ROOT_DIR/dist/apt-repo}"
POOL_REL="pool/main/s/shairdisplay-all-in-one"
DIST_REL="dists/stable/main/binary-$ARCH"

for tool in dpkg-scanpackages gzip md5sum sha256sum; do
  command -v "$tool" >/dev/null 2>&1 || { echo "ERROR: required tool '$tool' not found (install dpkg-dev)." >&2; exit 1; }
done

mkdir -p "$REPO_DIR/$POOL_REL" "$REPO_DIR/$DIST_REL"

if [ "$#" -gt 0 ]; then
  DEBS=("$@")
else
  shopt -s nullglob
  DEBS=("$ROOT_DIR"/dist/shairdisplay-all-in-one_*_"$ARCH".deb)
fi
if [ "${#DEBS[@]}" -eq 0 ]; then
  echo "ERROR: no .deb files found. Run packaging/deb/build-deb.sh first." >&2
  exit 1
fi
for deb in "${DEBS[@]}"; do
  [ -f "$deb" ] || { echo "ERROR: $deb not found" >&2; exit 1; }
  cp -f "$deb" "$REPO_DIR/$POOL_REL/"
  echo "Added to pool: $(basename "$deb")"
done

# Index every package in the pool (dpkg-scanpackages lists the highest version per package)
(
  cd "$REPO_DIR"
  dpkg-scanpackages "$POOL_REL" /dev/null > "$DIST_REL/Packages" 2>/dev/null
)
gzip -9 -c "$REPO_DIR/$DIST_REL/Packages" > "$REPO_DIR/$DIST_REL/Packages.gz"

# Release file (with checksums)
if command -v apt-ftparchive >/dev/null 2>&1; then
  ( cd "$REPO_DIR" && apt-ftparchive release dists/stable > dists/stable/Release )
else
  {
    echo "Origin: ShairDisplay"
    echo "Label: ShairDisplay All-in-One"
    echo "Suite: stable"
    echo "Codename: stable"
    echo "Architectures: $ARCH"
    echo "Components: main"
    echo "Description: ShairDisplay All-in-One apt repository"
    echo "Date: $(date -Ru)"
    echo "MD5Sum:"
    for f in "main/binary-$ARCH/Packages" "main/binary-$ARCH/Packages.gz"; do
      printf ' %s %s %s\n' "$(md5sum "$REPO_DIR/dists/stable/$f" | cut -d' ' -f1)" \
        "$(wc -c < "$REPO_DIR/dists/stable/$f" | tr -d ' ')" "$f"
    done
    echo "SHA256:"
    for f in "main/binary-$ARCH/Packages" "main/binary-$ARCH/Packages.gz"; do
      printf ' %s %s %s\n' "$(sha256sum "$REPO_DIR/dists/stable/$f" | cut -d' ' -f1)" \
        "$(wc -c < "$REPO_DIR/dists/stable/$f" | tr -d ' ')" "$f"
    done
  } > "$REPO_DIR/dists/stable/Release"
fi

echo
echo "apt repository ready: $REPO_DIR"
echo "  Packages: $(grep -c '^Package: ' "$REPO_DIR/$DIST_REL/Packages" || true) package(s)"
echo "  Latest  : $(awk '/^Version: / { v=$2 } END { print v }' "$REPO_DIR/$DIST_REL/Packages")"
