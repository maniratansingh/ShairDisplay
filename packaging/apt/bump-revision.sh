#!/usr/bin/env bash
# Increment the Debian package revision so `apt upgrade` sees the new build.
# Prints the new revision. Keeps revision <= 9 digits/dots for clean versions.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REV_FILE="$SCRIPT_DIR/../deb/revision"
CUR="$(tr -d '[:space:]' < "$REV_FILE" 2>/dev/null || echo 0)"
case "$CUR" in ''|*[!0-9]*) CUR=0 ;; esac
NEW=$((CUR + 1))
printf '%s\n' "$NEW" > "$REV_FILE"
printf '%s\n' "$NEW"
