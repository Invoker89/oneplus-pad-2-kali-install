#!/usr/bin/env bash
# Stage the rootfs hook and its assets into a disposable pad2-os checkout.
# Usage: stage-kali-rootfs-assets.sh /path/to/pad2-os [patched-gnome-network-displays]
set -euo pipefail

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  echo "usage: $0 /path/to/pad2-os [gnome-network-displays-binary]" >&2
  exit 2
fi

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
OS=$1
BIN=${2:-}
DEST="$OS/rootfs/kali-assets"

install -d -m 755 "$DEST"
install -m 755 "$ROOT_DIR/scripts/kali-rootfs-hook.sh" "$OS/rootfs/kali-rootfs-hook.sh"
install -m 755 "$ROOT_DIR/scripts/onboard-panel-guard.sh" "$DEST/onboard-panel-guard.sh"
install -m 755 "$ROOT_DIR/scripts/pad2-miracast.sh" "$DEST/pad2-miracast"
install -m 755 "$ROOT_DIR/scripts/caihong-panel-refresh.sh" "$DEST/caihong-panel-refresh"
install -m 755 "$ROOT_DIR/scripts/caihong-splash-fb.sh" "$DEST/caihong-splash-fb"
install -m 755 "$ROOT_DIR/scripts/x-boot-splash.py" "$DEST/x-boot-splash"
install -m 755 "$ROOT_DIR/scripts/caihong-x-watch.py" "$DEST/caihong-x-watch.py"
install -m 755 "$ROOT_DIR/scripts/patch-pogo-keys.py" "$DEST/patch-pogo-keys.py"
install -m 755 "$ROOT_DIR/scripts/camera/camera-switch" "$DEST/camera-switch"
install -m 755 "$ROOT_DIR/scripts/camera/camera-switch.py" "$DEST/camera-switch.py"
install -m 755 "$ROOT_DIR/scripts/camera/cam-caihong" "$DEST/cam-caihong"
install -m 755 "$ROOT_DIR/scripts/camera/gst-camera" "$DEST/gst-camera"
install -m 755 "$ROOT_DIR/scripts/camera/gst-camera-inspect" "$DEST/gst-camera-inspect"
install -m 755 "$ROOT_DIR/scripts/camera/kernel-compat.sh" "$DEST/kernel-compat.sh"
install -m 755 "$ROOT_DIR/scripts/camera/late-modules.sh" "$DEST/late-modules.sh"
install -m 644 "$ROOT_DIR/config/kali/camera.desktop" "$DEST/camera.desktop"
install -m 644 "$ROOT_DIR/config/kali/caihong-splash.service" "$DEST/caihong-splash.service"
install -m 644 "$ROOT_DIR/config/kali/caihong-kernel-compat.service" "$DEST/caihong-kernel-compat.service"
install -m 644 "$ROOT_DIR/config/kali/caihong-late-modules.service" "$DEST/caihong-late-modules.service"
install -m 644 "$ROOT_DIR/config/kali/camera-modules.list" "$DEST/camera-modules.list"
install -m 644 "$ROOT_DIR/config/kali/camera-modules-late.list" "$DEST/camera-modules-late.list"

for f in miracast.desktop 50-nm-kali.rules 50-nm-wifi-scan-kali.rules \
         onboard-panel-guard.service 99-pad2-kali.gschema.override; do
  install -m 644 "$ROOT_DIR/config/kali/$f" "$DEST/$f"
done
rm -rf "$DEST/home"
cp -a "$ROOT_DIR/config/kali/home" "$DEST/home"

test -n "$BIN"
test -s "$BIN"
install -m 755 "$BIN" "$DEST/gnome-network-displays"
echo "staged Kali rootfs assets into $OS/rootfs"
