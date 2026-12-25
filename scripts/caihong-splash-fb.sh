#!/bin/sh
# Paint the Kali boot splash on the msm framebuffer (stride 12032) early in sysinit,
# then stop touching fb0 as soon as X opens its socket so Xorg framebuffers are untouched.
F=/usr/share/caihong/splash.raw
[ -f "$F" ] || exit 0
PATH=/usr/sbin:/usr/bin:/sbin:/bin

# Pre-warm the default XFCE wallpaper into page cache so xfdesktop paints it quickly.
if [ -f /usr/share/backgrounds/kali/kali-cubes-16x9.jpg ]; then
  cat /usr/share/backgrounds/kali/kali-cubes-16x9.jpg >/dev/null 2>&1 || true
fi

# Wait for msmdrmfb (stride 12032), up to 6 s.
i=0; st=
while [ "$i" -lt 120 ]; do
  st=$(cat /sys/class/graphics/fb0/stride 2>/dev/null || true)
  [ "$st" = "12032" ] && break
  sleep 0.05; i=$((i + 1))
done
[ "$st" = "12032" ] || exit 0

BL=/sys/class/backlight/ktz8866-backlight
val=614
if [ -r "$BL/max_brightness" ]; then
  max=$(cat "$BL/max_brightness" 2>/dev/null || echo 2047)
  case "$max" in (*[!0-9]*|'') max=2047 ;; esac
  val=$(( max * 3 / 10 ))
fi
echo 0 > "$BL/bl_power" 2>/dev/null || true
echo "$val" > "$BL/brightness" 2>/dev/null || true
echo 0 > /sys/class/graphics/fb0/blank 2>/dev/null || true
cat "$F" > /dev/fb0 2>/dev/null || true

# Trigger fbdev modeset + unblank with current var (no DRM master handling).
/usr/bin/python3 - <<'PYC'
import fcntl, os
try:
    fd = os.open('/dev/fb0', os.O_RDWR | os.O_CLOEXEC)
    try:
        v = bytearray(fcntl.ioctl(fd, 0x4600, b'\x00' * 160))
        fcntl.ioctl(fd, 0x4601, bytes(v))
        fcntl.ioctl(fd, 0x4611, 0)
    finally:
        os.close(fd)
except Exception:
    pass
PYC

# Repaint only until X server socket appears (never touches Xorg framebuffers).
setsid sh -c 'i=0; while [ ! -S /tmp/.X11-unix/X0 ] && [ $i -lt 40 ]; do cat /usr/share/caihong/splash.raw > /dev/fb0 2>/dev/null || break; echo 0 > /sys/class/graphics/fb0/blank 2>/dev/null || true; sleep 0.1; i=$((i+1)); done' </dev/null >/dev/null 2>&1 &

echo "$val" > "$BL/brightness" 2>/dev/null || true
echo "caihong-splash-fb: clean fbdev modeset splash" > /dev/kmsg
exit 0
