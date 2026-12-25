#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Build Caihong libcamera 0.7.2+caihong from the public Osilvfe/libcamera source
# and stage it for kali-rootfs-hook.sh into <STAGE_DIR>/opt/caihong-camera-test/camera/.
# Runs natively on an arm64 host (CI uses ubuntu-24.04-arm).
#
# Usage: build-libcamera-caihong.sh STAGE_DIR
set -euo pipefail

if [ "$#" -lt 1 ] || [ "$#" -gt 1 ]; then
  echo "usage: $0 STAGE_DIR" >&2
  exit 2
fi

STAGE=$(mkdir -p "$1" && cd "$1" && pwd)
LIBCAMERA_REPO="https://github.com/Osilvfe/libcamera.git"
LIBCAMERA_COMMIT="b297636af143a0080a9a05db3eef17e1e279e36e"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/src"

for attempt in 1 2 3; do
  if git -C "$WORK/src" init -q && \
     git -C "$WORK/src" remote add origin "$LIBCAMERA_REPO" && \
     git -C "$WORK/src" fetch --depth 1 --no-tags origin "$LIBCAMERA_COMMIT"; then
    break
  fi
  echo "libcamera fetch attempt $attempt failed; retrying in 15s" >&2
  sleep 15
done
git -C "$WORK/src" checkout -q --detach FETCH_HEAD
test "$(git -C "$WORK/src" rev-parse HEAD)" = "$LIBCAMERA_COMMIT"
printf '0.7.2+caihong\n' > "$WORK/src/.tarball-version"

meson setup "$WORK/build" "$WORK/src" \
  --prefix=/opt/caihong-camera-test/camera \
  --libdir=lib \
  --buildtype=release \
  -Dwerror=false \
  -Dandroid=disabled \
  -Dcam=enabled \
  -Dcam-output-kms=disabled \
  -Dcam-output-sdl2=disabled \
  -Dcam-jpeg=disabled \
  -Ddocumentation=disabled \
  -Ddoc_werror=false \
  -Dgstreamer=enabled \
  -Dipas= \
  -Dlc-compliance=disabled \
  -Dlibdw=disabled \
  -Dlibunwind=disabled \
  -Dpipelines=simple \
  -Dpycamera=disabled \
  -Dqcam=disabled \
  -Dsoftisp-gpu=disabled \
  -Dtest=false \
  -Dtracing=disabled \
  -Dudev=enabled \
  -Dv4l2=disabled

DESTDIR="$STAGE" ninja -C "$WORK/build" -j"$(nproc)" install

P="$STAGE/opt/caihong-camera-test/camera"
for f in "$P/lib/libcamera.so.0.7.2" "$P/lib/libcamera-base.so.0.7.2" \
         "$P/lib/gstreamer-1.0/libgstlibcamera.so" "$P/bin/cam"; do
  test -s "$f" || { echo "missing libcamera output: $f" >&2; exit 1; }
done
rm -f "$P"/bin/cam.* 2>/dev/null || true
echo "staged Caihong libcamera 0.7.2+caihong into $P"
