#!/usr/bin/env bash
# ========================================================
# Check Mike Brady's upstream repositories for new commits.
#
#   • Up to date      → vendor/ is untouched, exit 0 (release is UI-only)
#   • New upstream    → vendor/<project> is refreshed from upstream master,
#                       the local patches in patches/<project>/ are re-applied,
#                       vendor/upstream.env is updated, exit 0
#   • Patch conflict  → affected vendor/ snapshot is rolled back untouched,
#                       exit 3 (manual rebase needed before building)
#
# Requirements: git, tar, patch, curl not needed (git ls-remote / git clone).
# ========================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=/dev/null
. "$ROOT_DIR/vendor/upstream.env"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/shairdisplay-upstream.XXXXXX")"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

CHANGED=0
CONFLICT=0

# refresh <display-name> <env-prefix> <repo-url> <current-commit> <current-tag> <vendor-dir> <patch-glob>
refresh() {
  local name="$1" prefix="$2" repo="$3" cur_commit="$4" cur_tag="$5" vendor_rel="$6" patch_glob="$7"
  local remote_head
  remote_head="$(git ls-remote "$repo" HEAD | awk '{ print $1 }')"
  if [ -z "$remote_head" ]; then
    echo "[$name] ERROR: could not read HEAD from $repo" >&2
    return 1
  fi
  if [ "$remote_head" = "$cur_commit" ]; then
    echo "[$name] up to date at ${cur_commit:0:12} ($cur_tag)"
    return 0
  fi
  echo "[$name] UPSTREAM UPDATE: ${cur_commit:0:12} -> ${remote_head:0:12}"
  CHANGED=1

  local work="$TMP/$prefix"
  git clone --quiet --depth 1 "$repo" "$work"
  local new_tag
  new_tag="$(cd "$work" && git describe --tags --always 2>/dev/null || git rev-parse --short HEAD)"

  # Backup current vendor snapshot for rollback
  cp -a "$ROOT_DIR/$vendor_rel" "$TMP/$prefix.vendor-backup"

  # Replace vendor snapshot with upstream tracked files (no .git)
  rm -rf "${ROOT_DIR:?}/$vendor_rel"
  mkdir -p "$ROOT_DIR/$vendor_rel"
  ( cd "$work" && git ls-files -z | tar --null -T - -cf - ) | tar -xf - -C "$ROOT_DIR/$vendor_rel"

  # Re-apply local patches
  local project_conflict=0
  if compgen -G "$patch_glob" >/dev/null; then
    local p
    for p in $patch_glob; do
      if ( cd "$ROOT_DIR/$vendor_rel" && patch -p1 --forward --dry-run < "$p" >/dev/null 2>&1 ); then
        ( cd "$ROOT_DIR/$vendor_rel" && patch -p1 --forward < "$p" >/dev/null )
        echo "[$name] re-applied $(basename "$p")"
      else
        echo "[$name] WARNING: local patch $(basename "$p") does not apply cleanly to upstream ${remote_head:0:12}" >&2
        project_conflict=1
      fi
    done
  else
    echo "[$name] no local patches to apply"
  fi

  if [ "$project_conflict" -ne 0 ]; then
    echo "[$name] rolling back vendor/$vendor_rel to the pinned version" >&2
    rm -rf "${ROOT_DIR:?}/$vendor_rel"
    cp -a "$TMP/$prefix.vendor-backup" "$ROOT_DIR/$vendor_rel"
    CONFLICT=1
    return 0
  fi

  # Update vendored metadata
  sed -i \
    -e "s|^${prefix}_COMMIT=.*|${prefix}_COMMIT=$remote_head|" \
    -e "s|^${prefix}_TAG=.*|${prefix}_TAG=$new_tag|" \
    "$ROOT_DIR/vendor/upstream.env"
  echo "[$name] vendor refreshed to $remote_head ($new_tag)"
}

refresh "Shairport Sync" "SHAIRPORT_SYNC" "$SHAIRPORT_SYNC_REPO" "$SHAIRPORT_SYNC_COMMIT" \
  "$SHAIRPORT_SYNC_TAG" "vendor/shairport-sync" "$ROOT_DIR/patches/shairport-sync/*.patch"
refresh "NQPTP" "NQPTP" "$NQPTP_REPO" "$NQPTP_COMMIT" "$NQPTP_TAG" \
  "vendor/nqptp" "$ROOT_DIR/patches/nqptp/*.patch"

echo
if [ "$CONFLICT" -ne 0 ]; then
  echo "RESULT: upstream changed but at least one local patch needs a manual rebase."
  echo "        Affected vendor snapshots were rolled back; nothing is broken."
  exit 3
fi
if [ "$CHANGED" -eq 0 ]; then
  echo "RESULT: upstream Shairport Sync and NQPTP are unchanged — UI-only update."
else
  echo "RESULT: vendor refreshed from upstream. Review 'git diff vendor/', commit, then build & publish."
fi
exit 0
