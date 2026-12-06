#!/usr/bin/env bash
#
# fix-mohjon-controller.sh — add a udev rule binding the Mohjon Storm
# (Jie Li XBOX 360 For Windows, USB 0xe2b7:0x122c) controller to the
# kernel xpad driver so Steam and games detect it automatically.
#
# Usage: ./helpers/fix-mohjon-controller.sh [--vid <hex>] [--pid <hex>]
#
set -euo pipefail

VID="e2b7"
PID="122c"

while [ $# -gt 0 ]; do
    case "$1" in
        --vid) VID="${2,,}"; shift 2 ;;
        --pid) PID="${2,,}"; shift 2 ;;
        -h|--help)
            printf 'Usage: %s [--vid <4-hex>] [--pid <4-hex>]\n' "$0"
            printf '  Defaults: --vid e2b7 --pid 122c (Mohjon Storm / Jie Li Xbox 360)\n'
            exit 0
            ;;
        *)
            printf '[fix-controller] ERROR: unknown argument: %s\n' "$1" >&2
            exit 2
            ;;
    esac
done

[[ "$VID" =~ ^[0-9a-f]{4}$ ]] || { printf '[fix-controller] ERROR: invalid VID: %s\n' "$VID" >&2; exit 2; }
[[ "$PID" =~ ^[0-9a-f]{4}$ ]] || { printf '[fix-controller] ERROR: invalid PID: %s\n' "$PID" >&2; exit 2; }

RULE_FILE="/etc/udev/rules.d/99-mohjon-storm-xpad-${VID}-${PID}.rules"
log() { printf '[fix-controller] %s\n' "$*"; }

TMP_RULE="$(mktemp)"
trap 'rm -f "$TMP_RULE"' EXIT
cat >"$TMP_RULE" <<EOF
# Bind Xbox 360 XInput interface (class ff/5d/01) of USB ${VID}:${PID} to xpad
ACTION=="add", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_interface", ATTRS{idVendor}=="${VID}", ATTRS{idProduct}=="${PID}", ATTR{bInterfaceClass}=="ff", ATTR{bInterfaceSubClass}=="5d", ATTR{bInterfaceProtocol}=="01", RUN+="/usr/bin/modprobe xpad", RUN+="/usr/bin/sh -c 'grep -qi \"${VID} ${PID}\" /sys/bus/usb/drivers/xpad/new_id 2>/dev/null || printf \"${VID} ${PID}\\n\" >/sys/bus/usb/drivers/xpad/new_id 2>/dev/null || true'"
EOF

sudo install -m 0644 -o root -g root "$TMP_RULE" "$RULE_FILE"
log "Installed udev rule: $RULE_FILE"

sudo udevadm control --reload-rules
sudo modprobe xpad
if ! sudo grep -qi "${VID} ${PID}" /sys/bus/usb/drivers/xpad/new_id 2>/dev/null; then
    printf '%s %s\n' "$VID" "$PID" | sudo tee /sys/bus/usb/drivers/xpad/new_id >/dev/null || true
fi
sudo udevadm trigger --subsystem-match=usb --attr-match=idVendor="$VID" --attr-match=idProduct="$PID" --action=add

sleep 1
if grep -qiE "Vendor=${VID}.*Product=${PID}|${VID}:${PID}" /proc/bus/input/devices 2>/dev/null; then
    log "Controller registered in input devices:"
    awk -v v="$VID" -v p="$PID" '
        BEGIN { RS=""; IGNORECASE=1 }
        $0 ~ ("Vendor=" v ".*Product=" p) && $0 ~ /js[0-9]/ { print $0 "\n" }
    ' /proc/bus/input/devices
else
    log "Rule installed. Plug in (or replug) the controller dongle to test."
fi
