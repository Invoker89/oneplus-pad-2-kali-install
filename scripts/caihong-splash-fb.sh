#!/bin/sh
# Paint the Kali boot splash after msm owns the panel (stride 12032).
# The initramfs paints splash-early.raw into the bootloader/efifb framebuffer
# (stride 12000); it stays visible while userspace starts because msm is not
# loaded by caihong-kernel-compat. Load msm here, wait for its fb0 and repaint
# splash.raw at 30 % before lightdm starts, so there is no black gap between
# the early splash and the msm splash.
F=/usr/share/caihong/splash.raw
[ -f "$F" ] || exit 0
PATH=/usr/sbin:/usr/bin:/sbin:/bin
modprobe msm 2>/dev/null || true
i=0; st=
while [ $i -lt 1200 ]; do
  st=$(cat /sys/class/graphics/fb0/stride 2>/dev/null)
  [ "$st" = "12032" ] && break
  sleep 0.05; i=$((i + 1))
done
[ "$st" = "12032" ] || exit 0
BL=/sys/class/backlight/ktz8866-backlight
if [ -r "$BL/max_brightness" ]; then
  max=$(cat "$BL/max_brightness" 2>/dev/null)
  [ -n "$max" ] && {
    echo 0 > "$BL/bl_power" 2>/dev/null || true
    echo $((max * 3 / 10)) > "$BL/brightness" 2>/dev/null || true
  }
fi
for v in /sys/class/vtconsole/vtcon*; do
  case "$(cat "$v/name" 2>/dev/null)" in
    *frame\ buffer*|*fbcon*) echo 0 > "$v/bind" 2>/dev/null || true ;;
  esac
done
cat "$F" > /dev/fb0 2>/dev/null || exit 0
sleep 0.3
cat "$F" > /dev/fb0 2>/dev/null || true
echo "caihong-splash-fb: painted" > /dev/kmsg
exit 0
