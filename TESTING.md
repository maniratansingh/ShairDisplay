# Testing & compatibility — ShairDisplay All-in-One

This page records **what was tested, on which device, and how you can test the
package on your own Raspberry Pi**.

## Reference device (tested on this device)

| Item | Value |
| :--- | :--- |
| Hardware | **Raspberry Pi 4 Model B Rev 1.5, 8 GB RAM** (`/proc/device-tree/model`) |
| Memory | 7818 MB total |
| OS | **Debian GNU/Linux 13 (trixie)** — 64-bit Raspberry Pi OS base |
| Kernel | 6.18.50+rpt-rpi-v8 (aarch64) |
| Desktop / kiosk | labwc (Wayland) + Chromium 156 full-screen kiosk on the Pi's HDMI display |
| Shairport Sync | **5.9** (`5.9-1-ga3d52b80-dirty`, commit `a3d52b80` + local timing-peer patch) |
| NQPTP | **1.2.9** (`1.2.9-dirty`, commit `ab8fb67` + local timing-peer patch) |
| ShairDisplay | **1.0.0** (`testing` branch commit `b8f84cc` as the base of `all-in-one`) |
| Runtime | Node.js v20.19.2, npm 9.2.0, Python 3.13.5 + Pillow 11.1.0, Chromium 156 |
| Audio output | ALSA `hw:Headphones` (reference config in `packaging/shairport-sync.conf`) |
| Receiver name | `AirPlay` (advertised via Avahi/mDNS), UI at `http://localhost:8080` |

The raw preflight report captured on this device is committed at
[`tests/reports/reference-raspberry-pi-4-8gb-2026-12-31.txt`](tests/reports/reference-raspberry-pi-4-8gb-2026-12-31.txt).

## How to run the tests on any Raspberry Pi

```bash
# from a checkout of the all-in-one branch:
./tests/run-tests.sh
# or, after installing the .deb / running the installer:
shairdisplay-preflight
```

`tests/run-tests.sh` runs:

1. **`npm test`** — JavaScript syntax checks for `server.js` and `public/app.js`.
2. **`tests/preflight.sh`** — 25 automated compatibility checks:

| Group | What is checked |
| :--- | :--- |
| device | Raspberry Pi model vs. the tested reference, RAM, OS codename, architecture, kernel |
| software | `shairport-sync -V` features (AirPlay2, ALSA, Avahi, OpenSSL, metadata, dbus, mpris) and version; `nqptp -V`; Node.js ≥ 18; npm; Python + Pillow; Chromium; kiosk tools (`wlrctl`, `xdotool`, `wlopm`, `curl`, `ss`) |
| services | `nqptp.service`, `shairport-sync.service`, `airplay-dashboard.service` are `active` |
| network | TCP ports **7000** (Shairport Sync) and **8080** (ShairDisplay) are listening; `/api/health` → `status: ok`; `/api/status` → `success: true` |
| telemetry | D-Bus names `org.mpris.MediaPlayer2.ShairportSync` and `org.gnome.ShairportSync`; `/dev/shm/nqptp` exists; artwork cache directory exists |
| audio | ALSA `output_device` configured in `/etc/shairport-sync.conf` is present in `aplay -l` |

Every run writes a shareable text report (default:
`tests/reports/preflight-<host>-<timestamp>.txt`, or `--report FILE`).

**Result meanings**

- `PASS` — check succeeded on this device.
- `WARN` — the device differs from the tested reference (different Pi model,
  less RAM, different OS, missing optional kiosk tools, ALSA device not found).
  The package may still work — please share the report so it can be added to
  the compatibility list.
- `FAIL` — a required component is missing or broken; exit code is `1`.

## Automated test results on the reference device (2026-12-31)

| Check | Result |
| :--- | :--- |
| `npm test` (syntax) | PASS |
| Preflight — device (model, memory, OS, arch) | PASS — matches reference |
| Preflight — software & features | PASS — Shairport Sync 5.9 (all features), NQPTP 1.2.9, Node 20, Pillow 11, Chromium 156 |
| Preflight — services & ports | PASS — 3/3 units active, ports 7000 & 8080 listening |
| Preflight — HTTP API | PASS — `/api/health` ok, `/api/status` success (reports Shairport Sync 5.9) |
| Preflight — D-Bus MPRIS + NQPTP shm + artwork cache | PASS |
| Preflight — ALSA device `hw:Headphones` | PASS |
| **Preflight total** | **25 checks — 25 passed, 0 warnings, 0 failed** |
| `packaging/update-upstream.sh` | PASS — both upstream repos reported up to date → UI-only update path |
| Vendored NQPTP + Shairport Sync build from `vendor/` | PASS (clean build with autoreconf/configure/make) |
| `.deb` build (`packaging/deb/build-deb.sh`) | PASS — `shairdisplay-all-in-one_1.0.0+shairport5.9.1.ga3d52b80+nqptp1.2.9-1_arm64.deb` (3.0 MB `.deb`, 12.6 MB installed) built on the reference Pi from the vendored sources |
| `apt install` of the built `.deb` on the reference Pi | PASS — `apt-get install` exit 0, `Status: install ok installed`; all 3 services active; installed `shairdisplay-preflight` = 25/25 checks pass |
| GitHub Actions publish (`.github/workflows/all-in-one-publish.yml`) | PASS — run `52915766886` (1m 26s, arm64 `debian:trixie` container): checked upstream, bumped revision to `-2`, built the `.deb`, built the apt repo and pushed it to `gh-pages:/apt`; revision bump committed back to `all-in-one` as `c3885a5` |
| Published apt repository over HTTPS | PASS — `https://maniratansingh.github.io/ShairDisplay/apt/dists/stable/Release` and `.../main/binary-arm64/Packages` reachable; `Packages` offers `1.0.0+shairport5.9.1.ga3d52b80+nqptp1.2.9-2`; the existing demo site at `/ShairDisplay/` still returns HTTP 200 |
| `apt update` / `apt-cache policy` on the reference Pi | PASS — source `deb [trusted=yes] https://maniratansingh.github.io/ShairDisplay/apt stable main` fetched; installed `-1`, candidate `-2` from the repository |
| `apt upgrade` from the published repository | PASS — on the reference Pi the package upgraded `1.0.0+shairport5.9.1.ga3d52b80+nqptp1.2.9-1` → `-2` fetched from `https://maniratansingh.github.io/ShairDisplay/apt` during `apt-get upgrade`; all 3 services stayed active and `shairdisplay-preflight` passed 25/25 afterwards |
| Live AirPlay playback (iPhone → receiver → kiosk UI) | **Manual step** — requires an AirPlay sender; see below |

### Manual check — live AirPlay 2 playback

The automated suite verifies the audio stack while idle (services, D-Bus names,
shared memory, ports, UI API). To verify end-to-end playback:

1. On an iPhone/iPad/Mac, open Control Centre / AirPlay and pick the receiver
   named **AirPlay** (advertised by Shairport Sync via Avahi).
2. Play a song. Check `curl -s http://127.0.0.1:8080/api/status` reports
   `"status":"Playing"` with title/artist/artwork, and the HDMI screen shows
   the Now Playing view; Tab 2 shows the VU meters / PTP scope moving.
3. Pause / seek / change volume from the phone — the UI should follow within a
   second.

## Tested / expected compatibility on other Raspberry Pis

| Device | Status |
| :--- | :--- |
| Raspberry Pi 4 Model B, 8 GB, Debian 13 (trixie) | ✅ **Tested reference** — 25/25 preflight checks pass |
| Other Raspberry Pi models (Pi 4 with 2/4 GB, Pi 5, Pi 3, Zero 2 W, …) | ⚠️ **Not yet tested** — expected to work on 64-bit Raspberry Pi OS with a desktop; run `shairdisplay-preflight` and open the report. Preflight will `WARN` about differences instead of failing |
| Non-Raspberry-Pi Debian 13 arm64 | ⚠️ Untested; preflight warns that hardware is not a Raspberry Pi |

Known hardware-dependent settings on other Pis:

- **ALSA output device** — `/etc/shairport-sync.conf` is installed from the
  reference Pi (`output_device = "hw:Headphones"`). On another Pi, list devices
  with `aplay -l` and put the matching `hw:...` name into `/etc/shairport-sync.conf`.
  Preflight warns if the configured device is not found.
- **Desktop user** — the `.deb`/installer run the dashboard service as the
  first regular user (uid ≥ 1000, `mrps` on the reference Pi) and configure
  kiosk autostart for that user. A different username works without edits.
- **Display** — the kiosk launcher targets 1920×1080 full-screen Chromium on
  labwc/Wayland (Raspberry Pi OS desktop). Other resolutions/compositors may
  need adjustments in `launch-display.sh`.
- **Architecture** — the published `.deb` is built for `arm64` on Debian 13
  (trixie). For a different Debian release or 32-bit OS, build from source on
  that device (`./packaging/deb/build-deb.sh` or `./install-all-in-one.sh`).
- **Upstream patches** — the two local patches (AirPlay 2 timing-peer handling
  in Shairport Sync and NQPTP) are included in the vendored sources and listed
  in `vendor/PROVENANCE.md`. If a future upstream update conflicts,
  `packaging/update-upstream.sh` stops with exit code 3 instead of publishing.
- **Pre-existing distro `shairport-sync` package** — on the reference Pi the
  Debian `shairport-sync` 4.3.7 package was already installed from the OS
  repositories. It is left in place but not used: the all-in-one package installs
  Shairport Sync 5.9 to `/usr/local/bin/shairport-sync` and its systemd unit to
  `/etc/systemd/system/shairport-sync.service`, which take precedence over the
  distro binary and unit.

## Adding your device to the compatibility list

Run the preflight on your Pi and share the generated report on GitHub:

```bash
shairdisplay-preflight --report ~/shairdisplay-preflight-my-pi.txt
```

Please include the report text in an issue/PR so your model can be marked as
tested.
