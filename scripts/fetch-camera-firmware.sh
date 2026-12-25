#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Fetch camera ICP firmware and BPS striping tables from the public upstream
# repository (Osilvfe/caihong-linux-rootfs) and verify SHA-256.
# Output layout matches /usr/lib/firmware (qcom/sm8650/...).
#
# Usage: fetch-camera-firmware.sh STAGE_FIRMWARE_DIR
set -euo pipefail

if [ "$#" -lt 1 ] || [ "$#" -gt 1 ]; then
  echo "usage: $0 STAGE_FIRMWARE_DIR" >&2
  exit 2
fi

DEST=$(mkdir -p "$1" && cd "$1" && pwd)
REV="29f192c32fbde4774d870e6bba011828c76d5d8b"
BASE="https://raw.githubusercontent.com/Osilvfe/caihong-linux-rootfs/$REV/firmware"

mkdir -p "$DEST/qcom/sm8650"
SUMS_FILE=$(mktemp)
trap 'rm -f "$SUMS_FILE"' EXIT
cat > "$SUMS_FILE" <<'SUMS'
017b854fb15f6f0889718065291f89d0e9624008906d17eed966ce6cd2d620ee  qcom/sm8650/CAMERA_ICP.mbn
ba1ac810e7da1c9b0f5a3699e685092ab814d8a1b96539adbea7c2c679144e5e  qcom/sm8650/bps-striping-bggr10-nv12-640x480.bin
bbb53931e0aa59260c0d088fe987be6260bfe214188f64ed8cd34c21fcce555a  qcom/sm8650/bps-striping-bggr10-nv12-3264x2448.bin
1a4181312c0c202901d1497fcb0189ea0ca2305236fd9ee0f4ec705902ee47c4  qcom/sm8650/bps-striping-bggr10-nv12-4208x3120.bin
724fcb90c347b695a18f3d2a647c2d03400a33293be54dd25605a32b5594e80b  qcom/sm8650/bps-striping-bggr10-nv12-1632x1224.bin
eedb39e1ac59c116a4ae53f654fb9254718918fc6cdc3c5a315f936aebca73da  qcom/sm8650/bps-striping-bggr10-nv12-2104x1560.bin
SUMS

if (cd "$DEST" && sha256sum -c --quiet "$SUMS_FILE") >/dev/null 2>&1; then
  echo "camera firmware already present and SHA-256 verified in $DEST/qcom/sm8650"
  exit 0
fi

while read -r sha rel; do
  [ -n "$sha" ] || continue
  ok=0
  for attempt in 1 2 3; do
    if curl -fsSL --retry 2 "$BASE/$rel" -o "$DEST/$rel.tmp" && \
       printf '%s  %s\n' "$sha" "$DEST/$rel.tmp" | sha256sum -c --quiet; then
      mv "$DEST/$rel.tmp" "$DEST/$rel"
      ok=1
      break
    fi
    echo "download retry $attempt: $rel" >&2
    rm -f "$DEST/$rel.tmp"
    sleep 10
  done
  test "$ok" = 1 || { echo "failed to fetch verified firmware: $rel" >&2; exit 1; }
done < "$SUMS_FILE"

(cd "$DEST" && sha256sum -c --quiet "$SUMS_FILE")
echo "camera firmware staged and SHA-256 verified in $DEST/qcom/sm8650"
