#!/bin/sh
BASE=/opt/caihong-camera-test
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
[ "$(uname -r)" = "7.4.0-g13eb708bbb65" ] || exit 0
while IFS= read -r m; do
  case "$m" in ''|\#*) continue ;; esac
  modprobe "$m" >/dev/null 2>&1 || true
done < "$BASE/caihong-modules-late.list"
exit 0
