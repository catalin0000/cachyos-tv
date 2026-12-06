# cachyos-tv

Turn a mini PC running **CachyOS Handheld Edition** into a living-room TV console with an on-demand **Miracast wireless display sink** launched directly from Steam Big Picture / Gaming Mode.

## Features

- **One-command setup (`setup.sh`):**
  - Configures passwordless `sudo` (`/etc/sudoers.d/99-<user>-nopasswd`) so Steam can launch the sink without password prompts.
  - Disables Wi-Fi power saving via udev (`/etc/udev/rules.d/70-wifi-powersave.rules`).
  - Installs GStreamer plugins (including `gst-plugin-va` for AMD VA-API hardware decoding), `dhcpcd`, `iw`, `util-linux`, and `networkmanager`.
  - Builds and installs `miraclecast-git` from the AUR.
  - Installs `miracast-sink` to `~/Projects/miracast-sink`.
- **Fast startup & clean Wi-Fi restore:** Drops Wi-Fi for the duration of the cast by default (no 20s STA+P2P stall), then restarts `wpa_supplicant` and reconnects your saved NetworkManager Wi-Fi connection on exit.
- **Low-latency fullscreen playback:** Patches `/usr/bin/miracle-gst` to drop privileges back to your user via `setpriv` and decode with `vah264dec` (falling back to `avdec_h264`), `rtpjitterbuffer latency=20`, `tsdemux latency=50`, and `glimagesink sync=false` over XWayland in Gaming Mode / Gamescope (or `waylandsink fullscreen=true sync=false` on Plasma Wayland).
- **Auto-returns to Steam:** Detects when your phone disconnects (or the viewer exits) and shuts down the sink cleanly so focus returns straight to Steam.

## Installation

On your CachyOS Handheld mini PC (in Desktop Mode or over SSH as your normal user, **not** `root`):

```bash
git clone https://github.com/catalin0000/cachyos-tv.git
cd cachyos-tv
./setup.sh
```

> **Tip:** Before running `setup.sh` on a fresh Btrfs install, consider taking a baseline snapshot (`sudo snapper -c root create -d "clean-cachyos-baseline"`).

## Add `miracast-sink` to Steam (Big Picture / Gaming Mode)

1. Switch to **Desktop Mode** (Power menu → *Switch to Desktop*).
2. Open **Steam**.
3. In the top menu, click **Games → Add a Non-Steam Game to My Library...** (or **+ Add a Game** in the bottom-left → *Add a Non-Steam Game*).
4. Click **Browse...**, change the file filter to **All Files**, and select:
   ```text
   /home/<your-user>/Projects/miracast-sink
   ```
5. Click **Add Selected Programs**.
6. *(Optional)* Right-click the new entry in your Steam Library → **Properties...** and rename it to **Miracast TV** (or **Screen Cast**).
7. Return to **Gaming Mode** (*Return to Gaming Mode* shortcut on the desktop).

## Usage

1. Launch **Miracast TV** from Steam.
2. On your phone, open Wireless Projection / Cast / Screencast (e.g., Honor *Wireless projection*, RedMagic *Screencast*, Samsung *Smart View*) and connect to **CachyOS TV**.
   - While waiting for a connection, Steam shows its loading spinner; you can cancel anytime via **Steam / Guide button → Exit Game**.
3. When you disconnect from your phone, `miracast-sink` automatically stops, restores Wi-Fi, and returns you to Steam.

### CLI Options & Environment Variables

```bash
~/Projects/miracast-sink [--stay] [--keepalive]
```

- `--stay`: Keep listening after a phone disconnects (useful from a terminal; exit with `Ctrl-C`).
- `--keepalive` (or `MIRACAST_KEEPALIVE=1`): Attempt concurrent STA+P2P internet during casting when your Wi-Fi chipset advertises it (falls back offline if association fails).
- `MIRACAST_NAME`: Override the advertised sink name (default: `CachyOS TV`).
- `MIRACAST_IFACE`: Override the auto-detected Wi-Fi interface (e.g., `wlan0`).

## Helpers

- `./helpers/fix-mohjon-controller.sh`: Installs a udev rule (`/etc/udev/rules.d/99-mohjon-storm-xpad-e2b7-122c.rules`) binding the Mohjon Storm / Jie Li Xbox 360 (`0xe2b7:0x122c`) XInput interface (`ff/5d/01`) to the kernel `xpad` driver so Steam detects it automatically. Accepts optional `--vid <hex> --pid <hex>` overrides.

## Logs & Troubleshooting

Logs are reset at the start of each run:

- `/tmp/miracast-wifid.log` — `miracle-wifid` P2P daemon log
- `/tmp/miracast-sinkctl.log` — `miracle-sinkctl` peer/connection state log
- `/tmp/miracast-gst.log` — GStreamer pipeline command and stdout/stderr output
- `/tmp/miracast-keepalive.log` — `wpa_cli` output when `--keepalive` is used

Common checks:
- **No devices / timeout on connect:** Make sure your firewall (if enabled) allows DHCP (`67/udp`), RTSP (`7236/tcp`), and RTP UDP traffic on the P2P interface, and verify your Wi-Fi driver advertises `P2P-client`/`P2P-GO` in `iw list`.
- **Phone support:** Miracast requires Wi-Fi Display support on the phone (most Honor, RedMagic, Samsung, and Xiaomi phones support it; Google Pixel phones only support Google Cast).
