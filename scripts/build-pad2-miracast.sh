#!/usr/bin/env bash
# Build gnome-network-displays 0.99.0 with the Pad 2 quality overrides
# (PAD2_WFD_RES / PAD2_WFD_BITRATE). Run inside an arm64 Kali rolling container:
#
#   docker run --rm --platform linux/arm64 \
#     -v "$PWD:/src:ro" -v "$PWD/out:/out" \
#     kalilinux/kali-rolling bash /src/scripts/build-pad2-miracast.sh /out
#
# Only the graphical `gnome-network-displays` binary is produced; the package's
# data files, daemon, stream helper and GStreamer plugins are installed by apt
# into the rootfs. The output binary is shipped in the private build repo only
# as a build artifact and is baked into rootfs.img at /opt/pad2-miracast/bin/.
set -euo pipefail

OUT=${1:-/out}
SRC_URL=${GND_SRC_URL:-https://kali.download/kali/pool/main/g/gnome-network-displays/gnome-network-displays_0.99.0.orig.tar.xz}
SRC_SHA256=1ece4a1bc822c7ebf725e8847b8ce8998b47d1ec1715a4b4ddb9ddd71691ed85
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq --no-install-recommends \
  build-essential meson ninja-build pkg-config gettext \
  ca-certificates curl xz-utils python3 \
  libadwaita-1-dev libavahi-client-dev libavahi-gobject-dev \
  libglib2.0-dev libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev \
  libgstrtspserver-1.0-dev libgtk-4-dev libjson-glib-dev libnm-dev \
  libportal-gtk4-dev libprotobuf-c-dev libpulse-dev libsoup-3.0-dev >/dev/null

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"

curl -fsSL "$SRC_URL" -o gnd.tar.xz
printf '%s  %s\n' "$SRC_SHA256" gnd.tar.xz | sha256sum -c -
tar -xf gnd.tar.xz
src="$work/gnome-network-displays-0.99.0"

python3 "$SCRIPT_DIR/patch-gnome-network-displays.py" "$src"

cd "$src"
meson setup build --prefix=/usr --buildtype=release \
  -Dbuild_daemon=false -Dfirewalld_zone=false -Dsystemd_resolved=false >/dev/null
ninja -C build >/dev/null

mkdir -p "$OUT"
install -m 755 build/src/gnome-network-displays "$OUT/gnome-network-displays"
ls -l "$OUT/gnome-network-displays"
echo "built $OUT/gnome-network-displays"
