# Credits & Attribution — ShairDisplay All-in-One

This package is a **personal integration project** by **Mani Ratan Singh**
([@maniratansingh](https://github.com/maniratansingh)). It bundles, builds and installs
the work of other open-source authors together with the ShairDisplay UI. Each
upstream project remains the property of its own authors and keeps its own license.

| Component | Author(s) | License | Source |
| :--- | :--- | :--- | :--- |
| **ShairDisplay** (web UI, kiosk launcher, backend, packaging, tests) | Mani Ratan Singh | MIT | https://github.com/maniratansingh/ShairDisplay |
| **Shairport Sync** (AirPlay 2 audio receiver) | Mike Brady & contributors | MIT-style per-file (core), third-party components under their own licenses (see `LICENSES/`) | https://github.com/mikebrady/shairport-sync |
| **NQPTP** (Not Quite PTP — AirPlay 2 timing daemon) | Mike Brady | GPL-2.0 | https://github.com/mikebrady/nqptp |

---

## Shairport Sync — Mike Brady

**All credit for the AirPlay / AirPlay 2 audio engine belongs to Mike Brady
([@mikebrady](https://github.com/mikebrady)) and the Shairport Sync contributors.**

Shairport Sync handles AirPlay 2 protocol negotiation, pairing/encryption, IEEE 1588
PTP multi-room synchronisation and bit-perfect ALSA playback. ShairDisplay is a
visual frontend and telemetry companion that runs **on top of** Shairport Sync.

- Upstream: https://github.com/mikebrady/shairport-sync
- Bundled version: see `vendor/upstream.env` (currently **5.9**, commit `a3d52b80`)
- Core files carry a permissive MIT-style license (originally by James Laird, 2011–2013;
  modifications by Mike Brady, 2014–2026). Third-party components included in the
  Shairport Sync source tree (ALAC decoder by David Hammerton, tinysvcmdns by Darell Tan,
  tinyhttp by Matthew Endsley, pair_ap and contributors, FFTConvolver by HiFi-LoFi,
  etc.) are listed in `LICENSES/Shairport-Sync-Third-Party.txt` with their own terms.
- A small local patch is applied on top of upstream (`patches/shairport-sync/`). It is
  documented in `vendor/PROVENANCE.md` and is not part of Mike Brady's release.

## NQPTP — Mike Brady

**NQPTP (Not Quite PTP)** is Mike Brady's companion timing daemon required by
Shairport Sync for AirPlay 2. It is distributed under the **GNU General Public
License v2** (`LICENSES/NQPTP-GPL-2.0.txt`).

- Upstream: https://github.com/mikebrady/nqptp
- Bundled version: currently **1.2.9**, commit `ab8fb67`
- A small local patch is applied on top of upstream (`patches/nqptp/`).

## ShairDisplay — Mani Ratan Singh

The display layer, REST/WebSocket backend, kiosk launcher, installer, tests, apt
packaging and the all-in-one build are this project's own work, released under the
MIT License (`LICENSES/ShairDisplay-MIT.txt`).

## Runtime dependencies (installed by apt / npm, not authored here)

- **Node.js** runtime and the npm packages **express** (MIT), **ws** (MIT) and
  **dbus-next** (MIT) — see `package-lock.json` for the full dependency tree.
- **Python 3 + Pillow (PIL)** for artwork palette extraction.
- **Chromium**, **labwc**, **wlrctl**, **xdotool**, **wlopm** for the kiosk display.
- System libraries linked by Shairport Sync / NQPTP and installed through apt:
  Avahi, ALSA, FFmpeg libraries (libavutil/libavcodec/libavformat/libswresample),
  OpenSSL, libplist, libsodium, libgcrypt, libconfig, libpopt, GLib, D-Bus, systemd,
  libcap, libsoxr, libuuid and their transitive dependencies.

## Notes

- Shairport Sync, NQPTP and ShairDisplay are independent projects. This package is
  not officially endorsed by or affiliated with Mike Brady; it simply builds and
  ships his unmodified (plus the documented local patch) sources with full credit
  and license notices.
- Full license texts and upstream source snapshots are kept in `LICENSES/`,
  `vendor/` and `patches/`, and are included in the built apt package under
  `/usr/share/doc/shairdisplay-all-in-one/`.
