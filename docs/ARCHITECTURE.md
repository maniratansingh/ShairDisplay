# The three components — what each one is and what it does

ShairDisplay All-in-One is built from **three separate, cooperating pieces**.
Each one has a single job; none of them can do the others' job. Two of them are
Mike Brady's upstream projects; the display layer is this project.

```
┌─────────────────────────────────────────────────────────────────────────┐
│  1. ShairDisplay  (this repo — Mani Ratan Singh)                        │
│     The UI / display layer: web dashboard + kiosk screen                │
│     https://github.com/maniratansingh/ShairDisplay                      │
└───────────────▲───────────────────────────────▲─────────────────────────┘
                │ D-Bus (MPRIS / ShairportSync) │ reads /dev/shm/nqptp,
                │ HTTP + WebSocket :8080        │ /proc/asound, /sys
┌───────────────┴───────────────────────────────┴─────────────────────────┐
│  2. Shairport Sync  (Mike Brady)                                        │
│     The AirPlay / AirPlay 2 audio receiver & audio engine               │
│     https://github.com/mikebrady/shairport-sync                         │
└───────────────▲─────────────────────────────────────────────────────────┘
                │ timing / clock sync (ports 319/320, shared memory)
┌───────────────┴─────────────────────────────────────────────────────────┐
│  3. NQPTP  (Mike Brady)                                                 │
│     The timing daemon that makes AirPlay 2 playback sync work           │
│     https://github.com/mikebrady/nqptp                                  │
└─────────────────────────────────────────────────────────────────────────┘
                ▲
                │  AirPlay 2 audio + metadata (Wi-Fi / Ethernet)
        iPhone / iPad / Mac
```

---

## 1. ShairDisplay — the UI layer (this project)

- **GitHub:** https://github.com/maniratansingh/ShairDisplay
- **Author:** Mani Ratan Singh (MIT License)
- **What it is:** the visual layer — a Node.js backend + web frontend + kiosk
  launcher that turns what the audio stack is doing into a room-scale Hi-Fi
  display.
- **What it does:**
  - Shows *Now Playing*: title, artist, album, artwork, dynamic colour palette
    extracted from the cover art, and a smooth playback progress bar.
  - Draws vintage-style VU meters, an ALSA buffer-depth meter and a PTP clock
    oscilloscope on the diagnostics tab.
  - Talks to **Shairport Sync** over D-Bus (`org.mpris.MediaPlayer2.ShairportSync`
    and `org.gnome.ShairportSync`) to read playback state, track metadata, artwork
    and volume — and to send remote-control commands.
  - Reads **NQPTP**'s shared memory (`/dev/shm/nqptp`) for clock-offset/jitter
    telemetry, plus Linux telemetry (`/proc/asound`, `/sys/class/thermal`).
  - Runs full-screen Chromium as a kiosk on the Pi's HDMI screen (auto-start on
    boot, crash recovery, screen wake on play).
- **What it does NOT do:** it does not speak the AirPlay protocol, does not
  receive or decode audio, and does not do any clock synchronisation. It only
  *displays and controls* what the other two components do.

## 2. Shairport Sync — the AirPlay / AirPlay 2 engine

- **GitHub:** https://github.com/mikebrady/shairport-sync
- **Author:** Mike Brady ([@mikebrady](https://github.com/mikebrady)) and contributors
- **What it is:** an open-source AirPlay and AirPlay 2 audio receiver for Linux
  and BSD. This is the component that actually **enables AirPlay** — it makes the
  Raspberry Pi appear as an AirPlay speaker on the network.
- **What it does:**
  - Advertises the receiver on the local network through Avahi/mDNS (the
    `_airplay._tcp` service — on the reference Pi it appears as **"AirPlay"**).
  - Handles AirPlay 2 session negotiation: RTSP, pairing, FairPlay/encryption,
    plist control messages (`SETUP`, `SETPEERS`, `RECORD`, ...).
  - Receives the audio stream from the iPhone/iPad/Mac, buffers and
    time-aligns it, decodes it (AAC/ALAC) and plays it bit-perfect through ALSA
    to the DAC / headphone jack.
  - Publishes metadata (title, artist, album, artwork, progress, volume) over
    D-Bus MPRIS and the metadata pipe, which ShairDisplay consumes.
- **What it does NOT do:** it has no graphical display of its own (beyond its
  own logs) and relies on NQPTP for AirPlay 2 timing.

## 3. NQPTP — "Not Quite PTP", the timing daemon for AirPlay 2

- **GitHub:** https://github.com/mikebrady/nqptp
- **Author:** Mike Brady ([@mikebrady](https://github.com/mikebrady))
- **License:** GPL-2.0
- **What it is:** a small daemon that implements the PTP-like (Precision Time
  Protocol, IEEE 1588-style) clock service that **Shairport Sync needs for
  AirPlay 2**. It is a companion dependency of Shairport Sync, not an MQTT or
  messaging broker.
- **What it does:**
  - Listens on the PTP ports (UDP 319/320) and exchanges timing messages with
    AirPlay 2 senders and other AirPlay 2 receivers.
  - Maintains the timing-peer list and clock records so multiple players agree
    on the same clock — this is what enables **AirPlay 2 playback and
    multi-room / grouped speaker synchronisation** to work properly.
  - Shares the current master-clock timing data with other processes through
    the `/dev/shm/nqptp` shared-memory file (which ShairDisplay reads for its
    PTP oscilloscope).
- **What it does NOT do:** it carries no audio and draws no UI. It is purely the
  timing/synchronisation service underneath AirPlay 2.

> **A note on the name "SharePlay":** in this documentation "AirPlay 2" is what
> people sometimes informally call SharePlay. Technically, the two are
> different Apple features: **AirPlay 2** is Apple's streaming/speaker protocol
> (enabled here by Shairport Sync + NQPTP), while SharePlay is Apple's
> FaceTime/watch-together feature. NQPTP is what makes AirPlay 2 timing and
> multi-room sync work; it is not related to MQTT.

---

## How a song gets from the iPhone to the screen

1. The iPhone discovers the receiver via Avahi/mDNS (advertised by Shairport Sync).
2. It negotiates an AirPlay 2 session with Shairport Sync (RTSP/plists, pairing,
   `SETUP` / `SETPEERS`).
3. Shairport Sync and NQPTP exchange timing information so the receiver is
   locked to the sender's clock (and to any other AirPlay 2 speakers in the
   group).
4. The iPhone streams audio; Shairport Sync decodes it and plays it out through
   ALSA to the DAC / headphone jack.
5. Shairport Sync publishes metadata and state on D-Bus; NQPTP publishes clock
   telemetry in `/dev/shm/nqptp`.
6. ShairDisplay's backend reads all of that, pushes it over WebSocket to the
   browser UI on port 8080, and Chromium renders it full-screen on the Pi's
   HDMI display.

## Who owns which part in this branch

| Component | Lives in | Built/installed from | Upstream |
| :--- | :--- | :--- | :--- |
| ShairDisplay UI | repository root (`server.js`, `public/`, ...) | `install.sh` / all-in-one installer / `.deb` | https://github.com/maniratansingh/ShairDisplay |
| Shairport Sync | `vendor/shairport-sync/` | `install-all-in-one.sh` / `packaging/deb/build-deb.sh` | https://github.com/mikebrady/shairport-sync |
| NQPTP | `vendor/nqptp/` | `install-all-in-one.sh` / `packaging/deb/build-deb.sh` | https://github.com/mikebrady/nqptp |

See [`CREDITS.md`](../CREDITS.md) for full attribution and [`LICENSES/`](../LICENSES/)
for the license texts of each component.
