#!/usr/bin/env bash
# ShairDisplay All-in-One — preflight & compatibility test
#
# Usage: tests/preflight.sh [--report FILE] [--no-report] [--quiet]
#
# Checks hardware, OS, build features, services, ports, HTTP API, D-Bus MPRIS,
# NQPTP shared memory and ALSA configuration. Writes a shareable report
# (default: ./preflight-<host>-<timestamp>.txt). Exit 0 = all checks passed
# (warnings allowed), exit 1 = at least one check failed.
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPORT=""
WRITE_REPORT=1
QUIET=0
while [ $# -gt 0 ]; do
  case "$1" in
    --report) REPORT="${2:-}"; shift 2 ;;
    --report=*) REPORT="${1#*=}"; shift ;;
    --no-report) WRITE_REPORT=0; shift ;;
    --quiet) QUIET=1; shift ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

if [ -z "$REPORT" ] && [ "$WRITE_REPORT" -eq 1 ]; then
  REPORT="$PWD/preflight-$(hostname -s 2>/dev/null || echo host)-$(date +%Y%m%d-%H%M%S).txt"
fi
if [ -n "$REPORT" ] && [ "$WRITE_REPORT" -eq 1 ]; then
  mkdir -p "$(dirname "$REPORT")"
  exec > >(tee "$REPORT") 2>&1
fi
if [ "$QUIET" -eq 1 ]; then
  exec >/dev/null
fi

PASS=0; WARN=0; FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS  %s\n' "$*"; }
warn() { WARN=$((WARN + 1)); printf 'WARN  %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL  %s\n' "$*"; }
info() { printf 'INFO  %s\n' "$*"; }
section() { printf '\n[%s]\n' "$*"; }

VERSION="unknown"
# When run from a checkout, metadata lives at the repo root; when installed
# (e.g. /usr/bin/shairdisplay-preflight from the .deb), it lives in the doc dir.
for DATA_DIR in "$ROOT_DIR" "/usr/share/doc/shairdisplay-all-in-one"; do
  if [ "$VERSION" = "unknown" ] && [ -r "$DATA_DIR/VERSION" ]; then
    VERSION="$(tr -d '[:space:]' < "$DATA_DIR/VERSION")"
  fi
  if [ -z "${SHAIRPORT_SYNC_TAG:-}" ] && [ -r "$DATA_DIR/vendor/upstream.env" ]; then
    # shellcheck source=/dev/null
    . "$DATA_DIR/vendor/upstream.env"
  fi
done

echo "ShairDisplay All-in-One — Preflight & Compatibility Report"
echo "============================================================"
echo "Generated : $(date '+%Y-%m-%d %H:%M:%S %z')"
echo "Host      : $(hostname 2>/dev/null || echo unknown)   User: $(id -un)"
echo "Package   : ShairDisplay all-in-one ${VERSION}  (Shairport Sync ${SHAIRPORT_SYNC_TAG:-?}, NQPTP ${NQPTP_TAG:-?})"
echo "Reference : Raspberry Pi 4 Model B, 8 GB RAM, Debian 13 (trixie), aarch64 — see TESTING.md"

# ------------------------------------------------------------------ device
section device
MODEL="unknown"
[ -r /proc/device-tree/model ] && MODEL="$(tr -d '\0' < /proc/device-tree/model)"
case "$MODEL" in
  "Raspberry Pi 4 Model B"*)
    pass "Hardware: $MODEL — matches the tested reference (Raspberry Pi 4 Model B, 8 GB)" ;;
  "Raspberry Pi"*)
    warn "Hardware: $MODEL — different from the tested reference (Raspberry Pi 4 Model B, 8 GB); run may still work, please share this report" ;;
  *)
    warn "Hardware: $MODEL — not a Raspberry Pi (reference: Raspberry Pi 4 Model B, 8 GB); unsupported/test-only" ;;
esac

MEM_KB="$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo 2>/dev/null || echo 0)"
MEM_MB=$((MEM_KB / 1024))
if [ "$MEM_MB" -ge 7000 ]; then
  pass "Memory: ${MEM_MB} MB (reference: 8 GB)"
elif [ "$MEM_MB" -ge 3500 ]; then
  warn "Memory: ${MEM_MB} MB — below the tested 8 GB reference; expected to work, please share this report"
else
  warn "Memory: ${MEM_MB} MB — low; the kiosk browser may be slow"
fi

OS_PRETTY="unknown"; OS_ID=""; OS_CODENAME=""
if [ -r /etc/os-release ]; then
  # shellcheck disable=SC1091
  . /etc/os-release
  OS_PRETTY="${PRETTY_NAME:-unknown}"; OS_ID="${ID:-}"; OS_CODENAME="${VERSION_CODENAME:-}"
fi
if [ "$OS_ID" = "debian" ] && [ "$OS_CODENAME" = "trixie" ]; then
  pass "OS: $OS_PRETTY — matches the tested Debian 13 (trixie)"
else
  warn "OS: $OS_PRETTY — reference was Debian 13 (trixie)"
fi

ARCH="$(uname -m)"
if [ "$ARCH" = "aarch64" ]; then
  pass "Architecture: aarch64"
else
  warn "Architecture: $ARCH — reference was aarch64 (64-bit Raspberry Pi OS)"
fi
info "Kernel: $(uname -r)"

# ------------------------------------------------------------------ software
section software
SP_BIN="$(command -v shairport-sync || true)"
if [ -n "$SP_BIN" ]; then
  SP_V="$("$SP_BIN" -V 2>&1 | head -1)"
  pass "shairport-sync binary: $SP_BIN"
  MISSING_FEATURES=""
  for feat in AirPlay2 ALSA Avahi OpenSSL metadata dbus mpris; do
    case "$SP_V" in *"$feat"*) ;; *) MISSING_FEATURES="$MISSING_FEATURES $feat" ;; esac
  done
  if [ -z "$MISSING_FEATURES" ]; then
    pass "shairport-sync features: AirPlay2, ALSA, Avahi, OpenSSL, metadata, dbus, mpris"
  else
    fail "shairport-sync built without:$MISSING_FEATURES (rebuild with the all-in-one configure flags)"
  fi
  case "$SP_V" in
    5.9*) pass "shairport-sync version: $SP_V" ;;
    *) warn "shairport-sync version: $SP_V — reference was 5.9 (5.9-1-ga3d52b80-dirty)" ;;
  esac
else
  fail "shairport-sync binary not found in PATH"
fi

NQ_BIN="$(command -v nqptp || true)"
if [ -n "$NQ_BIN" ]; then
  NQ_V="$("$NQ_BIN" -V 2>&1 | head -1)"
  case "$NQ_V" in
    *1.2.9*) pass "nqptp: $NQ_V" ;;
    *) warn "nqptp: $NQ_V — reference was 1.2.9 (smi11)" ;;
  esac
else
  fail "nqptp binary not found in PATH"
fi

if command -v node >/dev/null 2>&1; then
  NODE_V="$(node -v 2>/dev/null)"
  NODE_MAJOR="${NODE_V#v}"; NODE_MAJOR="${NODE_MAJOR%%.*}"
  if [ "${NODE_MAJOR:-0}" -ge 18 ] 2>/dev/null; then
    pass "Node.js: $NODE_V (18+ required)"
  else
    fail "Node.js: $NODE_V — version 18+ is required"
  fi
else
  fail "node not found in PATH (install nodejs)"
fi

if command -v npm >/dev/null 2>&1; then
  pass "npm: $(npm -v 2>/dev/null)"
else
  fail "npm not found in PATH"
fi

if command -v python3 >/dev/null 2>&1; then
  if PIL_V="$(python3 -c 'import PIL; print(PIL.__version__)' 2>/dev/null)"; then
    pass "Python: $(python3 -V 2>&1), Pillow $PIL_V"
  else
    fail "python3 Pillow (PIL) not available — install python3-pil"
  fi
else
  fail "python3 not found in PATH"
fi

if command -v chromium >/dev/null 2>&1; then
  CH_V="$(chromium --version 2>/dev/null | head -1)"
  pass "Chromium: ${CH_V:-installed}"
else
  warn "chromium not found in PATH — needed for the kiosk display"
fi

MISSING_TOOLS=""
for tool in wlrctl xdotool wlopm curl ss; do
  command -v "$tool" >/dev/null 2>&1 || MISSING_TOOLS="$MISSING_TOOLS $tool"
done
if [ -z "$MISSING_TOOLS" ]; then
  pass "Runtime tools present: wlrctl, xdotool, wlopm, curl, ss"
else
  warn "Missing runtime tools:$MISSING_TOOLS (needed for kiosk window control / display power)"
fi

# ------------------------------------------------------------------ services
section services
if command -v systemctl >/dev/null 2>&1; then
  for unit in nqptp.service shairport-sync.service airplay-dashboard.service; do
    STATE="$(systemctl is-active "$unit" 2>/dev/null || true)"
    if [ "$STATE" = "active" ]; then
      pass "systemd unit $unit is active"
    else
      fail "systemd unit $unit is ${STATE:-unknown} (see: systemctl status $unit)"
    fi
  done
else
  fail "systemctl not found"
fi

# ------------------------------------------------------------------ network & API
section network
if command -v ss >/dev/null 2>&1; then
  LISTEN="$(ss -H -ltn 2>/dev/null | awk '{ print $4 }')"
  for port in 7000 8080; do
    if printf '%s\n' "$LISTEN" | grep -qE "[:.]${port}\$"; then
      pass "TCP port $port is listening"
    else
      fail "TCP port $port is not listening"
    fi
  done
else
  warn "ss not available — TCP port checks skipped"
fi

HEALTH="$(curl -fsS -m 5 http://127.0.0.1:8080/api/health 2>/dev/null || true)"
if printf '%s' "$HEALTH" | grep -q '"status":"ok"'; then
  pass "ShairDisplay API: /api/health returned status ok"
else
  fail "ShairDisplay API: /api/health did not respond with status ok"
fi

STATUS="$(curl -fsS -m 5 http://127.0.0.1:8080/api/status 2>/dev/null || true)"
if printf '%s' "$STATUS" | grep -q '"success":true'; then
  pass "ShairDisplay API: /api/status returned success"
else
  fail "ShairDisplay API: /api/status did not return success"
fi
if [ -n "$STATUS" ]; then
  UI_SP_VERSION="$(printf '%s' "$STATUS" | grep -oE '"version":"[^"]*"' | head -1 | cut -d'"' -f4)"
  [ -n "${UI_SP_VERSION:-}" ] && info "Shairport Sync version as reported by /api/status: $UI_SP_VERSION"
fi

# ------------------------------------------------------------------ telemetry
section telemetry
if command -v busctl >/dev/null 2>&1; then
  BUS_LIST="$(busctl --system --no-pager list 2>/dev/null || true)"
  if printf '%s\n' "$BUS_LIST" | grep -q 'org.mpris.MediaPlayer2.ShairportSync'; then
    pass "D-Bus MPRIS name org.mpris.MediaPlayer2.ShairportSync is present"
  else
    fail "D-Bus MPRIS name org.mpris.MediaPlayer2.ShairportSync not found"
  fi
  if printf '%s\n' "$BUS_LIST" | grep -q 'org.gnome.ShairportSync'; then
    pass "D-Bus name org.gnome.ShairportSync is present"
  else
    warn "D-Bus name org.gnome.ShairportSync not found"
  fi
else
  warn "busctl not available — D-Bus checks skipped"
fi

if [ -e /dev/shm/nqptp ]; then
  pass "NQPTP shared memory /dev/shm/nqptp exists"
else
  fail "NQPTP shared memory /dev/shm/nqptp not found (is nqptp running?)"
fi

if [ -d /tmp/shairport-sync/.cache/coverart ]; then
  pass "Artwork cache /tmp/shairport-sync/.cache/coverart exists"
else
  warn "Artwork cache not created yet (normal before the first AirPlay artwork arrives)"
fi

# ------------------------------------------------------------------ audio
section audio
CONF=/etc/shairport-sync.conf
if [ -r "$CONF" ]; then
  OUT_DEV="$(sed -e 's://.*$::' "$CONF" | grep -oE 'output_device[[:space:]]*=[[:space:]]*"[^"]*"' | head -1 | sed -E 's/.*"([^"]*)"/\1/')"
  if [ -n "${OUT_DEV:-}" ]; then
    if command -v aplay >/dev/null 2>&1; then
      CARD="${OUT_DEV#hw:}"; CARD="${CARD%%,*}"
      if aplay -l 2>/dev/null | grep -qi -- "$CARD"; then
        pass "ALSA output device from $CONF: $OUT_DEV (found in aplay -l)"
      else
        warn "Configured ALSA output device $OUT_DEV not found in aplay -l — edit $CONF for this hardware (see: aplay -l)"
      fi
    else
      warn "aplay not available — ALSA device check skipped"
    fi
  else
    info "No output_device set in $CONF (Shairport Sync will use defaults)"
  fi
else
  warn "$CONF not found — Shairport Sync will use built-in defaults"
fi

# ------------------------------------------------------------------ manual step
section manual
info "MANUAL  Live AirPlay 2 playback: stream from an iPhone/iPad/Mac to the receiver, then"
info "        open http://localhost:8080 — /api/status should report playback 'Playing' with"
info "        title/artist/artwork, and the kiosk display should update within a second or two."

# ------------------------------------------------------------------ summary
TOTAL=$((PASS + WARN + FAIL))
printf '\n------------------------------------------------------------\n'
printf 'Summary: %d checks — %d passed, %d warning(s), %d failed\n' "$TOTAL" "$PASS" "$WARN" "$FAIL"
if [ "$FAIL" -eq 0 ]; then
  if [ "$WARN" -eq 0 ]; then
    echo "Result: PASS — device matches the tested reference configuration."
  else
    echo "Result: PASS (with warnings) — core checks passed; review warnings above."
  fi
  [ -n "$REPORT" ] && [ "$WRITE_REPORT" -eq 1 ] && echo "Report saved to: $REPORT"
  exit 0
else
  echo "Result: FAIL — $FAIL check(s) failed; see above."
  [ -n "$REPORT" ] && [ "$WRITE_REPORT" -eq 1 ] && echo "Report saved to: $REPORT"
  exit 1
fi
