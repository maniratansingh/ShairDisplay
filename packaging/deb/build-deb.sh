#!/usr/bin/env bash
# ========================================================
# Build one installable apt (.deb) package for ShairDisplay All-in-One.
#
# Builds NQPTP + Shairport Sync from vendor/ (vendored upstream sources),
# adds the ShairDisplay UI + its production npm dependencies, systemd units,
# docs, licenses and maintainer scripts, then packs everything with dpkg-deb.
#
# Run on the target architecture (e.g. on the Raspberry Pi, arm64) on
# Debian 13 (trixie) / Raspberry Pi OS trixie. Output:
#   dist/shairdisplay-all-in-one_<version>_<arch>.deb
# ========================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
# shellcheck source=/dev/null
. "$ROOT_DIR/vendor/upstream.env"

PKG=shairdisplay-all-in-one
VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/VERSION")"
REVISION="${DEB_REVISION:-$(tr -d '[:space:]' < "$SCRIPT_DIR/revision" 2>/dev/null || echo 1)}"
REVISION="$(printf '%s' "$REVISION" | tr -cd '0-9.')"
ARCH="$(dpkg --print-architecture)"
# Debian version: upstream_version may not contain '-' (only the revision may).
SP_VER="$(printf '%s' "${SHAIRPORT_SYNC_TAG:-dev}" | tr -c 'A-Za-z0-9.' '.')"
NQ_VER="$(printf '%s' "${NQPTP_TAG:-dev}" | tr -c 'A-Za-z0-9.' '.')"
DEB_VERSION="${VERSION}+shairport${SP_VER}+nqptp${NQ_VER}-${REVISION}"
OUT_DIR="${OUT_DIR:-$ROOT_DIR/dist}"
OUT_DEB="$OUT_DIR/${PKG}_${DEB_VERSION}_${ARCH}.deb"
MAINTAINER="Mani Ratan Singh <maniratanpratapsingh@gmail.com>"
HOMEPAGE="https://github.com/maniratansingh/ShairDisplay"

log() { printf '\n==> %s\n' "$*"; }

for tool in dpkg-deb dpkg autoreconf make npm node; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: required tool '$tool' not found." >&2
    echo "       Install build dependencies first (e.g. run ./install-all-in-one.sh, or see packaging/README.md)." >&2
    exit 1
  fi
done

BUILD_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/shairdisplay-deb.XXXXXX")"
cleanup() { rm -rf "$BUILD_ROOT"; }
trap cleanup EXIT

STAGE="$BUILD_ROOT/stage"
mkdir -p "$STAGE"
JOBS="$(nproc 2>/dev/null || echo 2)"
mkdir -p "$OUT_DIR"

# ------------------------------------------------------------------ NQPTP
log "Building NQPTP ${NQPTP_TAG:-} (vendor/nqptp)"
cp -a "$ROOT_DIR/vendor/nqptp" "$BUILD_ROOT/nqptp"
(
  cd "$BUILD_ROOT/nqptp"
  autoreconf -fi >/dev/null 2>&1
  ./configure --with-systemd-startup --with-systemdsystemunitdir=/usr/lib/systemd/system >/dev/null
  make -j"$JOBS" >/dev/null
  make install DESTDIR="$STAGE" >/dev/null
)

# ------------------------------------------------------------------ Shairport Sync
log "Building Shairport Sync ${SHAIRPORT_SYNC_TAG:-} (vendor/shairport-sync)"
cp -a "$ROOT_DIR/vendor/shairport-sync" "$BUILD_ROOT/shairport-sync"
(
  cd "$BUILD_ROOT/shairport-sync"
  autoreconf -fi >/dev/null 2>&1
  ./configure --sysconfdir=/etc --with-airplay-2 --with-alsa --with-avahi \
    --with-ssl=openssl --with-metadata --with-metadata-pipe \
    --with-dbus-interface --with-mpris-interface >/dev/null
  make -j"$JOBS" >/dev/null
  make install DESTDIR="$STAGE" >/dev/null
)

for f in "$STAGE/usr/local/bin/shairport-sync" "$STAGE/usr/local/bin/nqptp" \
         "$STAGE/usr/lib/systemd/system/nqptp.service"; do
  if [ ! -e "$f" ]; then
    echo "ERROR: expected build output missing after 'make install': $f" >&2
    exit 1
  fi
done

# Config is managed by postinst (reference copy only if none exists) — do not
# let the package own /etc/shairport-sync.conf, so user edits are never clobbered.
rm -f "$STAGE/etc/shairport-sync.conf" "$STAGE/etc/shairport-sync.conf.sample"
rmdir "$STAGE/etc" 2>/dev/null || true

# ------------------------------------------------------------------ systemd units
log "Installing systemd units"
# The Shairport Sync unit lives in /etc/systemd/system (same as the reference Pi and
# install-all-in-one.sh) so it cleanly overrides any distro 'shairport-sync' package
# unit in /usr/lib/systemd/system without file conflicts. This package ships
# Shairport Sync 5.9 in /usr/local/bin, which the unit's ExecStart points at.
install -d "$STAGE/etc/systemd/system/shairport-sync.service.d"
install -m 644 "$ROOT_DIR/packaging/shairport-sync.service" "$STAGE/etc/systemd/system/shairport-sync.service"
install -m 644 "$ROOT_DIR/packaging/shairport-sync.service.d/network.conf" \
  "$STAGE/etc/systemd/system/shairport-sync.service.d/network.conf"
# The dashboard unit is user-agnostic here; postinst writes a drop-in with the
# detected desktop user (and the Pi's existing /etc unit keeps working as-is).
sed -e '/^User=/d' -e '/^Group=/d' "$ROOT_DIR/airplay-dashboard.service" \
  > "$STAGE/usr/lib/systemd/system/airplay-dashboard.service"
chmod 644 "$STAGE/usr/lib/systemd/system/airplay-dashboard.service"

# ------------------------------------------------------------------ ShairDisplay UI
log "Staging ShairDisplay UI + production npm dependencies"
UI_STAGE="$STAGE/opt/airplay-dashboard"
mkdir -p "$UI_STAGE"
for item in server.js public package.json package-lock.json launch-display.sh install.sh \
            airplay-dashboard.service airplay-dashboard.desktop meter_left.svg meter_right.svg \
            LICENSE README.md screenshots; do
  [ -e "$ROOT_DIR/$item" ] && cp -a "$ROOT_DIR/$item" "$UI_STAGE/"
done
chmod +x "$UI_STAGE/launch-display.sh" "$UI_STAGE/install.sh"

cp "$ROOT_DIR/package.json" "$ROOT_DIR/package-lock.json" "$BUILD_ROOT/"
(
  cd "$BUILD_ROOT"
  npm ci --omit=dev --no-audit --no-fund >/dev/null 2>&1 || npm install --omit=dev --no-audit --no-fund >/dev/null
)
cp -a "$BUILD_ROOT/node_modules" "$UI_STAGE/node_modules"

# ------------------------------------------------------------------ docs / licenses / sources
log "Staging docs, licenses, patches and vendored sources"
DOCDIR="$STAGE/usr/share/doc/$PKG"
mkdir -p "$DOCDIR/LICENSES" "$DOCDIR/patches"
cp "$ROOT_DIR/CREDITS.md" "$ROOT_DIR/TESTING.md" "$ROOT_DIR/README.md" "$ROOT_DIR/VERSION" "$DOCDIR/"
cp "$ROOT_DIR"/LICENSES/* "$DOCDIR/LICENSES/"
cp -a "$ROOT_DIR/patches/." "$DOCDIR/patches/"
cp -a "$ROOT_DIR/vendor" "$DOCDIR/vendor"
cp "$ROOT_DIR/packaging/shairport-sync.conf" "$DOCDIR/shairport-sync.conf.reference"
install -d "$STAGE/usr/bin"
install -m 755 "$ROOT_DIR/tests/preflight.sh" "$STAGE/usr/bin/shairdisplay-preflight"
install -d "$STAGE/usr/share/doc/$PKG/examples"
cp "$ROOT_DIR/packaging/shairport-sync.service" "$ROOT_DIR/packaging/shairport-sync.service.d/network.conf" \
   "$ROOT_DIR/airplay-dashboard.service" "$STAGE/usr/share/doc/$PKG/examples/"

# ------------------------------------------------------------------ DEBIAN metadata
log "Generating DEBIAN/control and maintainer scripts"
LIB_PKGS="$(
  {
    { ldd "$STAGE/usr/local/bin/shairport-sync" 2>/dev/null || true
      ldd "$STAGE/usr/local/bin/nqptp" 2>/dev/null || true; } \
      | awk '/=> \// { print $3 }' | sort -u \
      | while IFS= read -r lib; do
          [ -n "$lib" ] || continue
          real="$(readlink -f "$lib" 2>/dev/null || printf '%s' "$lib")"
          dpkg -S "$real" 2>/dev/null | grep -v '^diversion' | head -1 | cut -d: -f1 || true
        done \
      | sort -u | { grep -Ev '^(libc6|libgcc-s1|libstdc\+\+6|zlib1g)?$' || true; } | paste -sd, -
  }
)"
BASE_DEPS="nodejs, npm, python3, python3-pil, chromium, wlrctl, xdotool, wlopm, curl, alsa-utils, avahi-daemon, dbus, libplist-2.0-4 | libplist3"
DEPENDS="$BASE_DEPS, $LIB_PKGS"
INSTALLED_SIZE="$(du -sk "$STAGE" | cut -f1)"

mkdir -p "$STAGE/DEBIAN"
cat > "$STAGE/DEBIAN/control" <<EOF
Package: $PKG
Version: $DEB_VERSION
Section: sound
Priority: optional
Architecture: $ARCH
Maintainer: $MAINTAINER
Homepage: $HOMEPAGE
Installed-Size: $INSTALLED_SIZE
Depends: $DEPENDS
Description: ShairDisplay All-in-One - AirPlay 2 receiver plus Hi-Fi display UI
 Bundles Shairport Sync ${SHAIRPORT_SYNC_TAG:-} and NQPTP ${NQPTP_TAG:-} by Mike Brady
 (vendored upstream sources under /usr/share/doc/$PKG/vendor) with the
 ShairDisplay web/kiosk UI by Mani Ratan Singh, prebuilt and ready to run on
 Raspberry Pi OS / Debian 13 arm64.
EOF

install -m 755 "$SCRIPT_DIR/postinst" "$STAGE/DEBIAN/postinst"
install -m 755 "$SCRIPT_DIR/prerm" "$STAGE/DEBIAN/prerm"
install -m 755 "$SCRIPT_DIR/postrm" "$STAGE/DEBIAN/postrm"

# ------------------------------------------------------------------ pack
log "Building $OUT_DEB"
rm -f "$OUT_DEB"
dpkg-deb --build --root-owner-group "$STAGE" "$OUT_DEB" >/dev/null

echo
echo "Built: $OUT_DEB"
echo "  Package : $PKG  Version: $DEB_VERSION  Architecture: $ARCH  Installed-Size: ${INSTALLED_SIZE} KB"
echo "  Install : sudo apt install $OUT_DEB"
echo "  Verify  : shairdisplay-preflight"
