#!/usr/bin/env bash
#
# setup.sh — configure CachyOS Handheld for TV gaming + Miracast sink.
# Run as your normal user (not root): ./setup.sh
#
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
    printf '[setup] ERROR: run as your normal user, not root.\n' >&2
    exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SINK_SRC="$SCRIPT_DIR/files/miracast-sink"
SINK_DEST="$HOME/Projects/miracast-sink"
TARGET_USER="$USER"

[ -f "$SINK_SRC" ] || { printf '[setup] ERROR: missing %s\n' "$SINK_SRC" >&2; exit 1; }

log() { printf '[setup] %s\n' "$*"; }

# Refresh sudo timestamp up front.
sudo -v

# 1. Passwordless sudo (99- prefix ensures it overrides CachyOS 10-installer).
SUDOERS_FILE="/etc/sudoers.d/99-${TARGET_USER}-nopasswd"
TMP_SUDOERS="$(mktemp)"
trap 'rm -f "$TMP_SUDOERS"' EXIT
printf '%s ALL=(ALL) NOPASSWD: ALL\n' "$TARGET_USER" >"$TMP_SUDOERS"
sudo visudo -cf "$TMP_SUDOERS" >/dev/null
sudo rm -f "/etc/sudoers.d/10-${TARGET_USER}-nopasswd"
sudo install -m 0440 -o root -g root "$TMP_SUDOERS" "$SUDOERS_FILE"
log "Configured passwordless sudo ($SUDOERS_FILE)."

# 2. Disable Wi-Fi power saving permanently via udev.
TMP_UDEV="$(mktemp)"
trap 'rm -f "$TMP_SUDOERS" "$TMP_UDEV"' EXIT
cat <<'EOF' >"$TMP_UDEV"
ACTION=="add", SUBSYSTEM=="net", KERNEL=="wl*", RUN+="/usr/bin/iw dev %k set power_save off"
EOF
sudo install -m 0644 -o root -g root "$TMP_UDEV" /etc/udev/rules.d/70-wifi-powersave.rules
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=net
log "Installed Wi-Fi power-save udev rule."

# 3. Install required packages (full sync to avoid partial upgrades on Arch/CachyOS).
PACMAN_PACKAGES=(
    base-devel
    git
    gst-plugins-good
    gst-plugins-base
    gst-plugins-bad
    gst-libav
    gst-plugin-va
    dhcpcd
    iw
    util-linux
    networkmanager
)
log "Installing base packages..."
sudo pacman -Syu --needed --noconfirm "${PACMAN_PACKAGES[@]}"

# 4. Install miraclecast-git from AUR if missing.
if ! pacman -Q miraclecast-git >/dev/null 2>&1; then
    AUR_DIR="/tmp/aur-build/miraclecast-git"
    mkdir -p /tmp/aur-build
    if [ -d "$AUR_DIR/.git" ]; then
        git -C "$AUR_DIR" pull --ff-only
    else
        rm -rf "$AUR_DIR"
        git clone https://aur.archlinux.org/miraclecast-git.git "$AUR_DIR"
    fi
    (cd "$AUR_DIR" && makepkg -si --noconfirm)
else
    log "miraclecast-git already installed."
fi

# 5. Install miracast-sink script.
install -Dm 0755 "$SINK_SRC" "$SINK_DEST"
log "Installed $SINK_DEST."

cat <<EOF

[setup] Complete.
Next step:
  1. Switch to Desktop Mode once and open Steam -> Games -> Add a Non-Steam Game...
  2. Select: $SINK_DEST
  3. Return to Gaming Mode and launch it whenever you want to cast from your phone.
EOF
