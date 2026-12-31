# Vendored upstream sources — provenance

The `vendor/` directory contains untouched snapshots of the upstream source trees
as listed in `vendor/upstream.env`, with the local patches from `patches/` already
applied. Build artifacts and `.git` directories are **not** included.

| Directory | Upstream | Commit | Tag |
| :--- | :--- | :--- | :--- |
| `vendor/shairport-sync/` | https://github.com/mikebrady/shairport-sync | `a3d52b80aa6aad8f51626781fc584bf2823d8d2d` | `5.9-1-ga3d52b80` (5.9 + 1 commit) |
| `vendor/nqptp/` | https://github.com/mikebrady/nqptp | `ab8fb67483411640fd7f1e193889482f2421c37c` | `1.2.9` |

## Local patches applied on top of upstream

### `patches/shairport-sync/0001-ap2-setpeers-timing-peers.patch`

Carried over from the reference Raspberry Pi, where it was an uncommitted local
change on top of v5.9:

- `player.h`: adds `ap2_peer_list` to the AirPlay 2 connection state.
- `rtsp.c`: `handle_setpeers()` parses the `SETPEERS` plist, stores routable peer
  addresses (skipping unscoped `fe80:` link-local IPv6 addresses) and, for the
  principal connection, re-programs the PTP timing list.
- `set_client_as_ptp_clock()` appends the stored peers to the `T <ip> ...` control
  message sent to NQPTP, so multi-room / group AirPlay 2 sessions register every
  timing peer.
- The list is freed during connection teardown.

### `patches/nqptp/0001-register-all-timing-peers.patch`

Also carried over from the reference Raspberry Pi:

- `nqptp-message-handlers.c`: when a timing peer list arrives on the control port,
  register the sender **and every supplied peer** in the client clock table (the
  upstream code registered only the first IP permanently), and clear stale master
  clock info when the client clock is inactive.

## How updates work

`packaging/update-upstream.sh` compares `vendor/upstream.env` with the latest
upstream `master` of both repositories. If upstream is unchanged, only the
ShairDisplay UI (and packaging) is released. If upstream moved, the script
refreshes the vendor snapshots, re-applies the patches above and updates
`vendor/upstream.env`; if a patch no longer applies cleanly it rolls that snapshot
back and asks for a manual rebase.

Both upstream projects keep their own license files inside `vendor/<project>/`
(`LICENSES/` + per-file headers for Shairport Sync, `LICENSE` for NQPTP).
