#!/usr/bin/env bash
# ========================================================
# One command to publish an update from an arm64 Debian 13 build host.
#
#   ./packaging/apt/publish-apt-repo.sh [--update-upstream] [--push]
#
#   1. --update-upstream : refresh vendor/ if Mike Brady's Shairport Sync or
#                          NQPTP moved upstream (UI-only release otherwise)
#   2. bump packaging/deb/revision  (so apt upgrade sees the new build)
#   3. build the .deb (packaging/deb/build-deb.sh)
#   4. rebuild dist/apt-repo (packaging/apt/build-apt-repo.sh)
#   5. --push : push dist/apt-repo to gh-pages:/apt (needs GitHub credentials)
#
# After a successful run, commit the bumped revision (and any vendor/ changes)
# on the all-in-one branch and push it to GitHub.
# ========================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
UPDATE_UPSTREAM=0
PUSH=0

while [ $# -gt 0 ]; do
  case "$1" in
    --update-upstream) UPDATE_UPSTREAM=1; shift ;;
    --push) PUSH=1; shift ;;
    -h|--help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

if [ "$UPDATE_UPSTREAM" -eq 1 ]; then
  echo "==> Checking upstream Shairport Sync / NQPTP for updates"
  set +e
  bash "$ROOT_DIR/packaging/update-upstream.sh"
  RC=$?
  set -e
  if [ "$RC" -eq 3 ]; then
    echo "Stopping: a local patch needs manual rebasing before the package can be built." >&2
    exit 3
  elif [ "$RC" -ne 0 ]; then
    echo "Stopping: upstream check failed." >&2
    exit "$RC"
  fi
fi

echo "==> Bumping package revision"
NEW_REV="$(bash "$SCRIPT_DIR/bump-revision.sh")"
echo "    revision -> $NEW_REV"

echo "==> Building .deb"
bash "$ROOT_DIR/packaging/deb/build-deb.sh"

echo "==> Building apt repository"
bash "$SCRIPT_DIR/build-apt-repo.sh"

if [ "$PUSH" -eq 1 ]; then
  echo "==> Publishing apt repository to gh-pages"
  bash "$SCRIPT_DIR/push-apt-repo.sh"
else
  echo
  echo "Local apt repository rebuilt at $ROOT_DIR/dist/apt-repo (not pushed; add --push to publish)."
fi

echo
echo "Next: commit packaging/deb/revision (and vendor/ if it changed) on all-in-one and push the branch."
