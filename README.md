# 🎵 ShairDisplay: AirPlay 2 Hi-Fi Music Display & Precision Diagnostics

[![Live Demo](https://img.shields.io/badge/Live%20Demo-GitHub%20Pages-brightgreen?style=for-the-badge&logo=github)](https://maniratansingh.github.io/ShairDisplay/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=for-the-badge)](https://opensource.org/licenses/MIT)

A room-scale, production-ready Now Playing display and vintage Hi-Fi diagnostic monitor for **Shairport Sync (AirPlay 2)** on Raspberry Pi / Linux.

👉 **[Launch Interactive Live Demo on GitHub Pages](https://maniratansingh.github.io/ShairDisplay/)** — Try the live demo directly in your browser with interactive sample tracks, monotonic progress seeking, ballistic VU meters, and dynamic backdrop styles.

Designed for dedicated 22-inch 1080p desktop monitors, wall-mounted displays, and TV screens connected to your Raspberry Pi streamer.

---

> [!IMPORTANT]
> ### 👑 Built for Shairport Sync by Mike Brady
> **ShairDisplay** is designed specifically as a visual frontend and telemetry companion for **[Shairport Sync](https://github.com/mikebrady/shairport-sync)**, the foundational open-source AirPlay & AirPlay 2 audio player created and maintained by **[Mike Brady (@mikebrady)](https://github.com/mikebrady)**.
> 
> All credit for the underlying audio magic belongs to **Mike Brady** — Shairport Sync handles the complex AirPlay 2 protocol negotiation, Apple FairPlay/session handling, IEEE 1588 PTP multi-room sync, and bit-perfect ALSA DAC audio streaming. **ShairDisplay runs on top of Shairport Sync**, tapping directly into its D-Bus MPRIS interface (`org.mpris.MediaPlayer2.Player`), NQPTP shared memory, and Linux ALSA kernel telemetry to bring the audio stream to life visually on your display.

---

## 🧩 Three Components, One Package

ShairDisplay is one of **three cooperating pieces**. Each has one job:

| # | Component | Who made it | What it does | GitHub |
| :-: | :--- | :--- | :--- | :--- |
| 1 | **ShairDisplay** (this repo) | Mani Ratan Singh | The **UI / display layer**: Now Playing screen, artwork colour palette, smooth progress, VU meters, PTP oscilloscope and the kiosk launcher. Reads D-Bus + telemetry and renders it on the HDMI screen. Does **not** handle audio or the AirPlay protocol. | [maniratansingh/ShairDisplay](https://github.com/maniratansingh/ShairDisplay) |
| 2 | **Shairport Sync** | [Mike Brady](https://github.com/mikebrady) | The **AirPlay / AirPlay 2 audio engine**: advertises the Pi on the network as an AirPlay speaker, negotiates the AirPlay 2 session (RTSP, pairing, encryption, plists), receives and decodes the audio, plays it through ALSA, and publishes metadata over D-Bus. | [mikebrady/shairport-sync](https://github.com/mikebrady/shairport-sync) |
| 3 | **NQPTP** ("Not Quite PTP") | [Mike Brady](https://github.com/mikebrady) | The **timing daemon that makes AirPlay 2 work**: exchanges PTP-style timing on UDP ports 319/320 and shares clock records through `/dev/shm/nqptp`, enabling AirPlay 2 playback and multi-room/grouped speaker sync. It is **not MQTT**, carries no audio and draws no UI. | [mikebrady/nqptp](https://github.com/mikebrady/nqptp) |

> **How they fit together:** iPhone / iPad / Mac —(AirPlay 2)→ **Shairport Sync** (audio) ⇄ **NQPTP** (timing) —(D-Bus + shared memory)→ **ShairDisplay** (UI on the screen).
>
> **A note on "SharePlay":** the Apple streaming protocol enabled here is **AirPlay 2** (often informally called SharePlay). Apple's FaceTime SharePlay is a separate feature. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for the full explanation of all three components, what each does and what each does **not** do.

### 📦 All-in-One branch (`all-in-one`)

This branch bundles all three components into one package with full credit and license notices ([CREDITS.md](CREDITS.md), [LICENSES/](LICENSES/)):

- `vendor/shairport-sync/` — **Shairport Sync 5.9** by Mike Brady (+ documented local AirPlay 2 timing-peer patch)
- `vendor/nqptp/` — **NQPTP 1.2.9** by Mike Brady (+ documented local timing-peer patch)
- repository root — **ShairDisplay** UI by Mani Ratan Singh

**Option A — install with apt (recommended on Raspberry Pi OS / Debian 13 arm64):**

```bash
echo "deb [trusted=yes] https://maniratansingh.github.io/ShairDisplay/apt stable main" | sudo tee /etc/apt/sources.list.d/shairdisplay.list
sudo apt update
sudo apt install shairdisplay-all-in-one        # first time
sudo apt update && sudo apt upgrade              # future updates (UI + upstream)
```

**Option B — build & install from source:**

```bash
git clone -b all-in-one https://github.com/maniratansingh/ShairDisplay.git
cd ShairDisplay
./install-all-in-one.sh
```

**Option C — build the `.deb` / apt repo / source tarball yourself:**

```bash
./packaging/deb/build-deb.sh            # -> dist/shairdisplay-all-in-one_<ver>_arm64.deb
./packaging/apt/build-apt-repo.sh       # -> dist/apt-repo/
./package-all-in-one.sh                 # -> dist/shairdisplay-all-in-one-<version>.tar.gz
./tests/run-tests.sh                    # syntax checks + preflight compatibility report
```

**Tested reference device:** Raspberry Pi 4 Model B (Rev 1.5), 8 GB RAM, Debian 13 (trixie), kernel 6.18.50+rpt-rpi-v8, aarch64 — see [TESTING.md](TESTING.md).
Run `shairdisplay-preflight` (or `tests/preflight.sh`) on any other Raspberry Pi to check compatibility and share the report.

**Updates:** `packaging/update-upstream.sh` checks Mike Brady's Shairport Sync and NQPTP repositories first — if upstream has a new commit it refreshes `vendor/`, re-applies the local patches and builds with it; if upstream is unchanged it ships a **UI-only** update. The apt repository is rebuilt on every push to `all-in-one` (GitHub Actions) and weekly. More in [packaging/README.md](packaging/README.md).

---

## 📸 Screenshots (Captured Live from Raspberry Pi HDMI Display)

### Tab 1: Room-Scale Now Playing (Dynamic Ambient Lighting & Smooth Progress)
![Tab 1: Now Playing](screenshots/now-playing.png)

### Tab 2: Vintage Analogue VU Meters & Hardware Diagnostics
![Tab 2: Advanced Diagnostics](screenshots/advanced-diagnostics.png)

---

## ✨ Features

- **🎨 Dynamic Artwork Palette Extraction:** Server-side Python PIL analyzes album cover JPEGs in real-time, diffusing vibrant ambient color glows and soft reflections that match whatever song is playing.
- **⏱️ Microsecond-Accurate Playback Progress:** Bound directly to Shairport Sync's D-Bus MPRIS interface with smooth 60 FPS monotonic client interpolation:
  - **Zero pause/resume reset:** Never snaps back to `0:00` when you pause or resume on your iPhone.
  - **Instant seek tracking:** Immediately catches up when you scrub forward or backward in Apple Music.
  - **Clean standby:** Automatically clears all metadata and returns cleanly to standby when playback stops.
- **📟 Dual Differentiated Analogue VU Instruments:**
  - **Left Meter (Channel 1):** Real-time AirPlay volume attenuation (`-20 dB` to `+3 dB`) with `PEAK 0dB` alert lamp.
  - **Right Meter (Channel 2):** Real Linux ALSA DAC hardware DMA buffer depth (`0%` to `100%`) with `XRUN ALERT` starvation indicator.
  - Ballistic needle spring physics modeled after vintage analog meters.
- **🔬 IEEE 1588 PTP Clock Oscilloscope:** Real-time CRT oscilloscope rendering grandmaster clock offset and jitter directly from `/dev/shm/nqptp`.
- **🛡️ 24/7 Kiosk Resilience & Boot Survival:**
  - **Auto-start on boot:** Systemd service and desktop compositor automatically launch the display into fullscreen application mode on reboot.
  - **Crash auto-recovery:** Built-in supervisor loop monitors Chromium and automatically respawns it within 2 seconds if a GPU hiccup or crash occurs.
  - **Sudden power-cut persistence:** Launcher cleans stale Chromium lock files automatically, eliminating "Chromium didn't shut down correctly" bubbles.
- **🌙 Smart Sleep & Instant Wake:**
  - **Screen Wake Lock:** Utilizes the HTML5 Screen Wake Lock API to prevent the monitor from sleeping or blanking while music is actively playing.
  - **Instant DPMS Wake on Play:** When your monitor enters power-saving sleep after prolonged silence, starting an AirPlay stream instantly wakes the HDMI screen via Wayland output power management (`wlopm`).
- **🖥️ Desktop Minimizing & Window Controls:**
  - Floating on-screen side pill and global keyboard shortcuts (`M`, `Super+D`, `F11`) allow you to minimize to the Raspberry Pi desktop anytime to use other apps.
- **⚡ 100% Real Hardware Telemetry:** **Zero fake data.** Every number, dial, and waveform comes from real sensors and system APIs (D-Bus, `/proc/asound`, `/dev/shm/nqptp`, `/sys/class/thermal`).

---

> [!NOTE]
> ### ⚠️ A Note on the Advanced Diagnostics Tab (From the Author)
> The Advanced Diagnostics view (featuring the dual analogue VU meters, ALSA hardware buffer depth, and PTP oscilloscope) was built because it looks incredible, retro, and visually captivating on a dedicated display!
>
> While it binds directly to real D-Bus volume attenuation, ALSA `/proc/asound` hardware frames, and `/dev/shm/nqptp` shared memory, **please take the advanced diagnostic readouts with a grain of salt!** I am an enthusiast who built this because I wanted an awesome, room-scale visual UI for my Raspberry Pi AirPlay streamer — I am not an audio engineer certifying laboratory instruments. The project is completely open source, so you are encouraged to inspect, verify, and refine the telemetry calculations to match your own DAC and hardware setup!

---

## 🚀 1-Step Quick Installation

If you already have a Raspberry Pi running `shairport-sync` (AirPlay 2) and want to connect it to an HDMI monitor or TV:

```bash
git clone https://github.com/maniratansingh/ShairDisplay.git
cd ShairDisplay
chmod +x install.sh
./install.sh
```

The installer will automatically:
1. Install dependencies (`nodejs`, `npm`, `python3-pil`, `wlrctl`, `xdotool`, `wlopm`).
2. Deploy the server and install production npm packages.
3. Configure and enable `airplay-dashboard.service` in systemd.
4. Set up desktop autostart so the display automatically launches on boot.
5. Create a clickable shortcut on your Raspberry Pi desktop.

---

## ⌨️ Desktop Controls & Keyboard Shortcuts

You can easily minimize the dashboard, toggle fullscreen, or return to the Raspberry Pi desktop at any time:

| Action | On-Screen Control | Keyboard Shortcut | System Keybind (`labwc`) |
| :--- | :--- | :---: | :---: |
| **Minimize to Desktop** | Floating side pill or Header **Desktop** button | **`M`** or **`D`** | **`Super + D`** / **`Super + M`** / **`Alt + F9`** |
| **Toggle Fullscreen** | Header / Side **⛶** button | **`F11`** | **`F11`** |
| **Switch Tabs (Tab 1 / Tab 2)** | Top Navigation buttons | **`1`** (Now Playing) / **`2`** (Diagnostics) / **`T`** | — |
| **Stop / Close Display** | Header **✕** button | **`Q`** | **`Alt + F4`** |
| **Emergency Kill Display** | — | — | **`Ctrl + Alt + Escape`** |

To reopen after minimizing, click the dashboard icon on the Raspberry Pi panel or double-click the **ShairDisplay (AirPlay 2)** desktop icon.

---

## 🛠️ Requirements

- **Platform:** Raspberry Pi 4 Model B (or compatible Linux SBC / Debian 12/13 / Raspberry Pi OS).
- **Audio Stack:**
  - **[Shairport Sync](https://github.com/mikebrady/shairport-sync)** compiled with AirPlay 2 (`--with-airplay-2`), D-Bus (`--with-dbus-interface`), and MPRIS (`--with-mpris-interface`).
  - **[NQPTP](https://github.com/mikebrady/nqptp)** (PTP Clock Synchronization Daemon by Mike Brady).
  - ALSA audio output.
- **Runtime:** Node.js 18+, Python 3 with `Pillow` (`python3-pil`).

---

## 📂 Architecture

```
Apple Sender (iPhone / iPad / Mac)
       │
       ▼ (AirPlay 2 Audio & Metadata Plist)
Shairport Sync by Mike Brady (AirPlay 2 Receiver)
       ├──> D-Bus (org.mpris.MediaPlayer2.Player & org.gnome.ShairportSync)
       ├──> ALSA DAC Hardware Driver (/proc/asound/.../status)
       └──> NQPTP Shared Memory (/dev/shm/nqptp)
       │
       ▼
ShairDisplay Server (Node.js Express + WebSocket Server on Port 8080)
       │
       ▼ (60 FPS Real-Time WebSocket Telemetry Broadcast)
Web Display UI (HTML5 / Vanilla CSS / ES6 Client-Monotonic Engine)
```

---

## 📜 License

MIT License. See [LICENSE](LICENSE) for details.
