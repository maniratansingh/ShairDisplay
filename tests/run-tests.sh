#!/usr/bin/env bash
# ShairDisplay All-in-One — automated test entry point
#
# Usage: tests/run-tests.sh [--report FILE | --no-report]
#
#   1. npm test  — JavaScript syntax checks (server.js, public/app.js)
#   2. preflight — hardware, software, services, ports, API, D-Bus, NQPTP & ALSA checks
#
# Exit 0 = all tests passed (warnings allowed), exit 1 = something failed.
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPORT_ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --report) REPORT_ARGS=(--report "${2:-}"); shift 2 ;;
    --report=*) REPORT_ARGS=(--report "${1#*=}"); shift ;;
    --no-report) REPORT_ARGS=(--no-report); shift ;;
    -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done
if [ ${#REPORT_ARGS[@]} -eq 0 ]; then
  REPORT_ARGS=(--report "$SCRIPT_DIR/reports/preflight-$(hostname -s 2>/dev/null || echo host)-$(date +%Y%m%d-%H%M%S).txt")
fi

RC=0
echo "== [1/2] npm test — JavaScript syntax checks =="
if [ -f "$ROOT_DIR/package.json" ]; then
  if ( cd "$ROOT_DIR" && npm test --silent ); then
    echo "npm test: PASS"
  else
    echo "npm test: FAIL"
    RC=1
  fi
else
  echo "npm test: FAIL (package.json not found in $ROOT_DIR)"
  RC=1
fi

echo
echo "== [2/2] preflight — system compatibility checks =="
if ! bash "$SCRIPT_DIR/preflight.sh" "${REPORT_ARGS[@]}"; then
  RC=1
fi

echo
if [ "$RC" -eq 0 ]; then
  echo "ALL AUTOMATED TESTS PASSED"
else
  echo "SOME TESTS FAILED — see output above"
fi
exit "$RC"
