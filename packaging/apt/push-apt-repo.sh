#!/usr/bin/env bash
# ========================================================
# Publish dist/apt-repo/ to the gh-pages branch of ShairDisplay under apt/
# so that the apt repository is served at:
#   https://maniratansingh.github.io/ShairDisplay/apt
#
# Run on a machine that can push to GitHub (gh auth / git credentials), or
# export GITHUB_TOKEN for token-based https auth.
#
# Usage: packaging/apt/push-apt-repo.sh [--source DIR] [--remote URL] [--dry-run]
# ========================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
SOURCE="$ROOT_DIR/dist/apt-repo"
REMOTE="https://github.com/maniratansingh/ShairDisplay.git"
BRANCH="gh-pages"
DRY_RUN=0

while [ $# -gt 0 ]; do
  case "$1" in
    --source) SOURCE="${2:-}"; shift 2 ;;
    --remote) REMOTE="${2:-}"; shift 2 ;;
    --branch) BRANCH="${2:-}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

if [ ! -d "$SOURCE" ]; then
  echo "ERROR: apt repository not found at $SOURCE (run packaging/apt/build-apt-repo.sh first)." >&2
  exit 1
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/shairdisplay-pages.XXXXXX")"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT

CLONE_URL="$REMOTE"
if [ -n "${GITHUB_TOKEN:-}" ]; then
  CLONE_URL="$(printf '%s' "$REMOTE" | sed "s#^https://#https://x-access-token:${GITHUB_TOKEN}@#")"
fi

echo "Cloning $BRANCH branch..."
git clone --quiet --branch "$BRANCH" --depth 1 "$CLONE_URL" "$WORK/pages"

rm -rf "$WORK/pages/apt"
cp -a "$SOURCE" "$WORK/pages/apt"

cd "$WORK/pages"
git add -A apt
if git diff --cached --quiet; then
  echo "apt/ is already up to date — nothing to publish."
  exit 0
fi
LATEST="$(ls apt/pool/main/s/shairdisplay-all-in-one/*.deb 2>/dev/null | sort -V | tail -1 | xargs -r basename)"
git -c user.name="${GIT_AUTHOR_NAME:-Mani Ratan Singh}" \
    -c user.email="${GIT_AUTHOR_EMAIL:-maniratanpratapsingh@gmail.com}" \
    commit --quiet -m "apt: publish ${LATEST:-update} ($(date -u +%Y-%m-%dT%H:%MZ))"
if [ "$DRY_RUN" -eq 1 ]; then
  echo "Dry run: apt/ prepared in $WORK/pages (not pushed). Latest: ${LATEST:-none}"
  exit 0
fi
git push --quiet origin "$BRANCH"
echo "Published apt repository to $BRANCH:/apt/ (latest: ${LATEST:-unknown})"
