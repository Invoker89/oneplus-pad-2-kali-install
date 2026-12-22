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
