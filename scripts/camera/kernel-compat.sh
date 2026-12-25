#!/bin/sh
# Camera stack on caihong:
# - On 7.3 kernels the ported camera modules are shipped inside the initramfs and
#   loaded automatically by udev/modalias, and the firmware comes from rootfs
#   /usr/lib/firmware (merged into tmpfs by initramfs init). Do NOT overwrite
#   firmware here (OTA CAMERA_ICP.mbn differs from the BPS-compatible build).
# - On the legacy Osilvfe 7.4 kernel keep the original modules/firmware handoff.
BASE=/opt/caihong-camera-test
K=$(uname -r)
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
if [ "$K" = "7.4.0-g13eb708bbb65" ]; then
    mkdir -p /usr/lib/modules
    cp -a "$BASE/modules-7.4/." /usr/lib/modules/ 2>/dev/null || true
    cp -a "$BASE/fw-7.4/." /usr/lib/firmware/ 2>/dev/null || true
    while IFS= read -r m; do
        case "$m" in ''|\#*) continue ;; esac
        modprobe "$m" >/dev/null 2>&1 || true
    done < "$BASE/caihong-modules.list"
fi
exit 0
