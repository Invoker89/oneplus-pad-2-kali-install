#!/bin/sh
# Select firmware and load modules matching the running kernel.
# Runs early (before udev-trigger) when booted with the Osilvfe 7.4 camera kernel.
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
else
    if [ -d "$BASE/backup-fw" ]; then
        cp -a "$BASE/backup-fw/." /usr/lib/firmware/ 2>/dev/null || true
    fi
fi
exit 0
