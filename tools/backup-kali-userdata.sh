#!/usr/bin/env bash
# Run on the tablet in Kali before reinstalling (flashing a new rootfs.img).
# Saves /home/kali and the custom /etc parts that are not baked into the image
# into one directory with SHA256SUMS; copy the directory to your computer.
#
#   sudo bash tools/backup-kali-userdata.sh [OUTDIR]
#   scp -r /tmp/pad2-backup-YYYY-MM-DD <user>@<pc>:/backup/
set -euo pipefail

USER_NAME=${KALI_USER:-kali}
STAMP=$(date +%F)
OUT=${1:-/tmp/pad2-backup-$STAMP}
mkdir -p "$OUT"

tar -C /home -czf "$OUT/kali-home-$STAMP.tar.gz" "$USER_NAME"

paths=()
for p in X11/xorg.conf.d systemd/system polkit-1/rules.d pad2-pogo-kbd \
         NetworkManager/conf.d NetworkManager/system-connections \
         udev/rules.d modprobe.d lightdm default; do
  [ -e "/etc/$p" ] && paths+=("$p")
done
if [ "${#paths[@]}" -gt 0 ]; then
  tar -C /etc -czf "$OUT/kali-etc-$STAMP.tar.gz" "${paths[@]}"
fi

( cd "$OUT" && sha256sum ./*.tar.gz > SHA256SUMS )
echo "Backup bundle: $OUT"
ls -lh "$OUT"
echo "Copy it to your computer: scp -r $OUT <user>@<pc>:/backup/"
