#!/usr/bin/env bash
# ========================================================
# ShairDisplay All-in-One — single-package installer
#
# Builds and installs, from the sources vendored in this repository:
#   • NQPTP         (Mike Brady)   — vendor/nqptp
#   • Shairport Sync(Mike Brady)   — vendor/shairport-sync
#   • ShairDisplay   (Mani Ratan Singh) — this repository
#
# Run as your normal desktop user (NOT with sudo); the script calls sudo
# where needed. Tested on Raspberry Pi 4 Model B (8 GB), Debian 13 (trixie).
# ========================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
[ -f "$SCRIPT_DIR/vendor/upstream.env" ] && . "$SCRIPT_DIR/vendor/upstream.env"
VERSION="$(tr -d '[:space:]' < "$SCRIPT_DIR/VERSION" 2>/dev/null || echo unknown)"

SKIP_APT=0
SKIP_NQPTP=0
SKIP_SHAIRPORT=0
SKIP_UI=0
SKIP_PREFLIGHT=0

usage() {
  cat <<EOF
ShairDisplay All-in-One installer v${VERSION}

Usage: ./install-all-in-one.sh [options]

Options:
  --skip-apt        Do not run apt-get (assume build/runtime packages are installed)
  --skip-nqptp      Do not rebuild/install NQPTP (keep the existing binary)
  --skip-shairport  Do not rebuild/install Shairport Sync (keep the existing binary)
  --skip-ui         Do not deploy the ShairDisplay UI
  --skip-preflight  Do not run the preflight test at the end
  -h, --help        Show this help

Environment:
  TARGET_USER   Desktop user for the UI service/autostart (default: \$SUDO_USER or \$USER)
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --skip-apt) SKIP_APT=1 ;;
    --skip-nqptp) SKIP_NQPTP=1 ;;
    --skip-shairport) SKIP_SHAIRPORT=1 ;;
    --skip-ui) SKIP_UI=1 ;;
    --skip-preflight) SKIP_PREFLIGHT=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

if [ "$(id -u)" -eq 0 ]; then
  TARGET_USER="${TARGET_USER:-${SUDO_USER:-root}}"
else
  TARGET_USER="${TARGET_USER:-${SUDO_USER:-$(id -un)}}"
fi
if [ "$TARGET_USER" = "root" ] || [ -z "$TARGET_USER" ]; then
  echo "ERROR: run this installer as your normal desktop user (not as root / sudo)." >&2
  echo "       It calls sudo itself for the steps that need root." >&2
  exit 1
fi
if ! id -u "$TARGET_USER" >/dev/null 2>&1; then
  echo "ERROR: TARGET_USER '$TARGET_USER' does not exist." >&2
  exit 1
fi
TARGET_GROUP="$(id -gn "$TARGET_USER")"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

if ! command -v sudo >/dev/null 2>&1; then
  echo "ERROR: sudo is required." >&2
  exit 1
fi
sudo -v

# Optional: run the shell's own steps as another desktop user (if launched via sudo)
run_as_target() {
  if [ "$(id -un)" = "$TARGET_USER" ]; then
    bash -c "$1"
  else
    sudo -u "$TARGET_USER" -H bash -c "$1"
  fi
}

BUILD_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/shairdisplay-build.XXXXXX")"
cleanup() { rm -rf "$BUILD_ROOT"; }
trap cleanup EXIT

step() { printf '\n==> %s\n' "$*"; }

JOBS="$(nproc 2>/dev/null || echo 2)"

APT_PACKAGES=(
  build-essential autoconf automake libtool pkg-config git ca-certificates curl
  libplist-dev libssl-dev libavahi-client-dev libasound2-dev libpopt-dev libconfig-dev
  libsodium-dev libgcrypt20-dev uuid-dev libavutil-dev libavcodec-dev libavformat-dev
  libswresample-dev libglib2.0-dev libdbus-1-dev libsystemd-dev libcap-dev libsoxr-dev
  nodejs npm python3-pil wlrctl xdotool wlopm chromium
)

echo "=========================================================="
echo "  ShairDisplay All-in-One installer v${VERSION}"
echo "  UI user: ${TARGET_USER}   |   Shairport Sync ${SHAIRPORT_SYNC_TAG:-?}  |  NQPTP ${NQPTP_TAG:-?}"
echo "=========================================================="

# ---------------------------------------------------------------- 1. apt
if [ "$SKIP_APT" -eq 0 ]; then
  step "Installing build & runtime dependencies with apt"
  sudo apt-get update
  sudo apt-get install -y "${APT_PACKAGES[@]}"
else
  echo "==> Skipping apt package installation (--skip-apt)"
fi

# ---------------------------------------------------------------- 2. NQPTP
if [ "$SKIP_NQPTP" -eq 0 ]; then
  step "Building NQPTP ${NQPTP_TAG:-} from vendor/nqptp"
  rm -rf "$BUILD_ROOT/nqptp"
  cp -a "$SCRIPT_DIR/vendor/nqptp" "$BUILD_ROOT/nqptp"
  (
    cd "$BUILD_ROOT/nqptp"
    autoreconf -fi
    ./configure --with-systemd-startup --with-systemdsystemunitdir=/usr/lib/systemd/system
    make -j"$JOBS"
    sudo make install
  )
else
  echo "==> Skipping NQPTP build (--skip-nqptp)"
fi

# ---------------------------------------------------------------- 3. Shairport Sync
if [ "$SKIP_SHAIRPORT" -eq 0 ]; then
  step "Building Shairport Sync ${SHAIRPORT_SYNC_TAG:-} from vendor/shairport-sync"
  rm -rf "$BUILD_ROOT/shairport-sync"
  cp -a "$SCRIPT_DIR/vendor/shairport-sync" "$BUILD_ROOT/shairport-sync"
  (
    cd "$BUILD_ROOT/shairport-sync"
    autoreconf -fi
    ./configure --sysconfdir=/etc --with-airplay-2 --with-alsa --with-avahi \
      --with-ssl=openssl --with-metadata --with-metadata-pipe \
      --with-dbus-interface --with-mpris-interface
    make -j"$JOBS"
    sudo make install
  )
else
  echo "==> Skipping Shairport Sync build (--skip-shairport)"
fi

# ---------------------------------------------------------------- 4. system config
step "Configuring Shairport Sync service, user and reference config"
if ! getent group shairport-sync >/dev/null 2>&1; then
  sudo groupadd --system shairport-sync
fi
if ! id -u shairport-sync >/dev/null 2>&1; then
  sudo useradd --system --gid shairport-sync --home-dir /run/shairport-sync \
    --shell /usr/sbin/nologin --no-create-home shairport-sync
fi
sudo usermod -aG audio shairport-sync >/dev/null 2>&1 || true

sudo install -m 644 "$SCRIPT_DIR/packaging/shairport-sync.service" \
  /etc/systemd/system/shairport-sync.service
sudo install -d /etc/systemd/system/shairport-sync.service.d
sudo install -m 644 "$SCRIPT_DIR/packaging/shairport-sync.service.d/network.conf" \
  /etc/systemd/system/shairport-sync.service.d/network.conf
if [ ! -e /etc/shairport-sync.conf ]; then
  sudo install -m 644 "$SCRIPT_DIR/packaging/shairport-sync.conf" /etc/shairport-sync.conf
  echo "Installed reference /etc/shairport-sync.conf (adjust alsa.output_device for your hardware)."
else
  echo "Keeping existing /etc/shairport-sync.conf (never overwritten)."
fi
sudo systemctl daemon-reload
sudo systemctl enable nqptp.service >/dev/null
sudo systemctl restart nqptp.service
sleep 1
sudo systemctl enable shairport-sync.service >/dev/null
sudo systemctl restart shairport-sync.service

# ---------------------------------------------------------------- 5. UI
if [ "$SKIP_UI" -eq 0 ]; then
  step "Deploying ShairDisplay UI to /opt/airplay-dashboard"
  UI_DIR="/opt/airplay-dashboard"
  sudo mkdir -p "$UI_DIR"
  UI_ITEMS=(
    server.js public package.json package-lock.json launch-display.sh install.sh
    airplay-dashboard.service airplay-dashboard.desktop meter_left.svg meter_right.svg
    LICENSE README.md screenshots
  )
  for item in "${UI_ITEMS[@]}"; do
    [ -e "$SCRIPT_DIR/$item" ] || continue
    sudo cp -a "$SCRIPT_DIR/$item" "$UI_DIR/"
  done
  sudo chown -R "$TARGET_USER:$TARGET_GROUP" "$UI_DIR"

  step "Running ShairDisplay install.sh as $TARGET_USER"
  run_as_target "cd '$UI_DIR' && SKIP_APT='$SKIP_APT' bash ./install.sh"

  # Make the backend service run as the invoking desktop user (portable across usernames)
  step "Pointing airplay-dashboard.service at $TARGET_USER"
  sudo sed -i -e "s/^User=.*/User=$TARGET_USER/" -e "s/^Group=.*/Group=$TARGET_GROUP/" \
    /etc/systemd/system/airplay-dashboard.service
  sudo systemctl daemon-reload
  sudo systemctl restart airplay-dashboard.service
else
  echo "==> Skipping ShairDisplay UI deployment (--skip-ui)"
fi

# ---------------------------------------------------------------- 6. preflight
if [ "$SKIP_PREFLIGHT" -eq 0 ]; then
  step "Running preflight checks"
  REPORT="${TARGET_HOME:-$HOME}/shairdisplay-preflight-$(hostname -s 2>/dev/null || echo host)-$(date +%Y%m%d-%H%M%S).txt"
  if ! bash "$SCRIPT_DIR/tests/preflight.sh" --report "$REPORT"; then
    echo >&2
    echo "Preflight reported failures. See the report above: $REPORT" >&2
    exit 1
  fi
fi

echo
echo "=========================================================="
echo "  All-in-One installation complete"
echo "    • Audio stack : Shairport Sync ${SHAIRPORT_SYNC_TAG:-} + NQPTP ${NQPTP_TAG:-} (by Mike Brady)"
echo "    • Display UI  : ShairDisplay ${VERSION} — http://localhost:8080"
echo "    • Kiosk       : auto-starts on the desktop for $TARGET_USER (launch-display.sh)"
echo "    • Preflight   : bash $SCRIPT_DIR/tests/run-tests.sh"
echo "  Credits & licenses: $SCRIPT_DIR/CREDITS.md, $SCRIPT_DIR/LICENSES/"
echo "=========================================================="
