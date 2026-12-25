#!/usr/bin/env bash
# Runs inside the Kali rootfs chroot (ROOTFS_HOOK contract of pad2-os):
# create the desktop user, grant sudo, enable autologin and a graphical target,
# and bake the OnePlus Pad 2 (caihong) defaults into the image:
#   - 30 % backlight at boot (systemd-backlight masked, brightness-init.service)
#   - stable USB Wi-Fi dongle names (wlanusb / wlanac / wlanac2; ath12k = wlan0)
#   - rtw88 USB dongles in USB2 mode (switch_usb_mode=0)
#   - Wi-Fi powersave off
#   - us,ru keyboard layout with Alt+Shift toggle (system + Xfce xfconf)
#   - original Smart Keyboard touchpad via synaptics (KA026_A_1.5.2)
#   - Miracast launcher + patched gnome-network-displays + NetworkManager polkit
#   - Onboard tray icon guard service (survives xfce4-panel restarts)
# Only affects the offline image; never touches a tablet.
#
# Usage: kali-rootfs-hook.sh ROOTFS [PAD2_OS_SRC]
# Assets are staged into $PAD2_OS_SRC/rootfs/kali-assets by
# scripts/stage-kali-rootfs-assets.sh.
set -euo pipefail

R=$1
SRC=${2:-}
ASSETS="$SRC/rootfs/kali-assets"
for f in onboard-panel-guard.sh pad2-miracast miracast.desktop 50-nm-kali.rules \
         50-nm-wifi-scan-kali.rules onboard-panel-guard.service \
         99-pad2-kali.gschema.override gnome-network-displays \
         camera-switch camera-switch.py cam-caihong gst-camera gst-camera-inspect \
         kernel-compat.sh camera.desktop caihong-kernel-compat.service \
         camera-modules.list camera-modules-late.list late-modules.sh \
         caihong-late-modules.service caihong-panel-refresh caihong-splash-fb \
         x-boot-splash caihong-x-watch.py \
         caihong-splash.service patch-pogo-keys.py; do
  if [ ! -s "$ASSETS/$f" ]; then
    echo "kali rootfs hook: missing staged asset: $ASSETS/$f" >&2
    exit 1
  fi
done
if [ ! -d "$ASSETS/home/.config/xfce4" ]; then
  echo "kali rootfs hook: missing staged home config: $ASSETS/home" >&2
  exit 1
fi
USER_NAME=${KALI_USER:-kali}
USER_PASS=${KALI_PASSWORD:-kali}

if ! chroot "$R" id -u "$USER_NAME" >/dev/null 2>&1; then
  for g in video input render audio netdev; do
    chroot "$R" groupadd -f "$g"
  done
  chroot "$R" useradd -m -s /bin/bash -c "Kali" \
    -G video,input,render,audio,netdev "$USER_NAME"
  printf '%s:%s\n' "$USER_NAME" "$USER_PASS" | chroot "$R" chpasswd
fi

printf '%s ALL=(ALL) ALL\n' "$USER_NAME" > "$R/etc/sudoers.d/10-kali"
chmod 440 "$R/etc/sudoers.d/10-kali"
chroot "$R" groupadd -f autologin
chroot "$R" usermod -aG autologin "$USER_NAME"

if [ -x "$R/usr/sbin/lightdm" ]; then
  mkdir -p "$R/etc/lightdm/lightdm.conf.d"
  printf '[Seat:*]\nautologin-user=%s\nautologin-user-timeout=0\n' "$USER_NAME" \
    > "$R/etc/lightdm/lightdm.conf.d/10-caihong-autologin.conf"
  # Keep X on the same VT1 (no VT1->VT7 switch gap) and paint splash on X root before session windows map.
  # Note: minimum-vt belongs in [LightDM]; in [Seat:*] LightDM ignores it as unknown option.
  printf '[LightDM]\nminimum-vt=1\n\n[Seat:*]\ndisplay-setup-script=/usr/local/sbin/x-boot-splash\n' \
    > "$R/etc/lightdm/lightdm.conf.d/20-boot-splash-root.conf"
  chroot "$R" systemctl enable lightdm >/dev/null 2>&1 || true
elif [ -x "$R/usr/sbin/gdm3" ] || [ -x "$R/usr/sbin/gdm" ]; then
  mkdir -p "$R/etc/gdm3"
  sed -i 's/^#\? *AutomaticLoginEnable.*/AutomaticLoginEnable = true/; s/^#\? *AutomaticLogin *=.*/AutomaticLogin = '"$USER_NAME"'/' \
    "$R/etc/gdm3/daemon.conf"
  chroot "$R" systemctl enable gdm3 >/dev/null 2>&1 || chroot "$R" systemctl enable gdm >/dev/null 2>&1 || true
else
  # No display manager: autologin on tty1 so the tablet is usable headless.
  mkdir -p "$R/etc/systemd/system/getty@tty1.service.d"
  printf '[Service]\nExecStart=\nExecStart=-/sbin/agetty --autologin %s --noclear %%I $TERM\n' "$USER_NAME" \
    > "$R/etc/systemd/system/getty@tty1.service.d/10-caihong-autologin.conf"
fi

chroot "$R" systemctl set-default graphical.target >/dev/null 2>&1 || true

# Local timezone (override with KALI_TIMEZONE=... in the build environment).
KALI_TIMEZONE=${KALI_TIMEZONE:-Europe/Moscow}
if [ -f "$R/usr/share/zoneinfo/$KALI_TIMEZONE" ]; then
  ln -sf "/usr/share/zoneinfo/$KALI_TIMEZONE" "$R/etc/localtime"
  printf '%s\n' "$KALI_TIMEZONE" > "$R/etc/timezone"
fi

# --- Pad 2 defaults baked into the image -----------------------------------

# 1) Brightness: after a reboot systemd-backlight could restore the Xfce
#    minimum (409/2047, looks like a black screen). Mask the backlight restore
#    unit and set 30 % (614/2047) at every boot.
install -d -m 755 "$R/usr/local/sbin"
cat > "$R/usr/local/sbin/brightness-init.sh" <<'EOF'
#!/bin/sh
# Set a readable backlight level at boot (30 % of max).
BL=/sys/class/backlight/ktz8866-backlight
i=0
while [ ! -e "$BL/brightness" ] && [ $i -lt 50 ]; do sleep 0.2; i=$((i+1)); done
[ -e "$BL/brightness" ] || exit 0
max=$(cat "$BL/max_brightness" 2>/dev/null) || exit 0
val=$(( max * 3 / 10 ))
echo "$val" > "$BL/brightness"
f=/var/lib/systemd/backlight/platform-a98000.i2c:backlight:ktz8866-backlight
[ -w "$f" ] && echo "$val" > "$f" || true
exit 0
EOF
chmod 755 "$R/usr/local/sbin/brightness-init.sh"

install -d -m 755 "$R/etc/systemd/system/multi-user.target.wants"
cat > "$R/etc/systemd/system/brightness-init.service" <<'EOF'
[Unit]
Description=Set a readable backlight level at boot (30 %)
After=local-fs.target systemd-udev-trigger.service caihong-splash.service
Before=display-manager.service

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/brightness-init.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
chmod 644 "$R/etc/systemd/system/brightness-init.service"
ln -sfn ../brightness-init.service \
  "$R/etc/systemd/system/multi-user.target.wants/brightness-init.service"
ln -sfn /dev/null \
  "$R/etc/systemd/system/systemd-backlight@backlight:ktz8866-backlight.service"

# 2) Stable interface names for the in-tree Realtek USB dongles; the built-in
#    ath12k always keeps wlan0 regardless of probe order.
install -d -m 755 "$R/etc/udev/rules.d"
cat > "$R/etc/udev/rules.d/70-rtl8xxxu-name.rules" <<'EOF'
# Give the in-tree rtl8xxxu (RTL8192EU) USB dongle a stable interface name, so
# the built-in ath12k always keeps wlan0 no matter which probes first.
SUBSYSTEM=="net", ACTION=="add", DRIVERS=="rtl8xxxu", NAME="wlanusb"
EOF
cat > "$R/etc/udev/rules.d/70-rtw88-name.rules" <<'EOF'
# Give the in-tree rtw88 USB dongles stable interface names so the built-in
# ath12k always keeps wlan0 regardless of probe order.
SUBSYSTEM=="net", ACTION=="add", DRIVERS=="rtw88_8812au", NAME="wlanac"
SUBSYSTEM=="net", ACTION=="add", DRIVERS=="rtw88_8821au", NAME="wlanac2"
EOF
chmod 644 "$R/etc/udev/rules.d/70-rtl8xxxu-name.rules" \
  "$R/etc/udev/rules.d/70-rtw88-name.rules"

# 3) Tenda U12 (RTL8812AU) and the 8821AU combo: the SuperSpeed path on this
#    tablet's USB3 host is unstable (resets/EPROTO); keep rtw88 USB in USB2.
install -d -m 755 "$R/etc/modprobe.d"
cat > "$R/etc/modprobe.d/rtw88-usb-usb2.conf" <<'EOF'
# Keep rtw88 USB dongles in USB2 high-speed mode: the SuperSpeed path on this
# tablet's USB3 host is unstable (repeated resets / EPROTO).
options rtw88_usb switch_usb_mode=0
EOF
chmod 644 "$R/etc/modprobe.d/rtw88-usb-usb2.conf"

# 4) Wi-Fi powersave off (NetworkManager wifi.powersave = 2 means disabled).
install -d -m 755 "$R/etc/NetworkManager/conf.d"
cat > "$R/etc/NetworkManager/conf.d/20-wifi-powersave-off.conf" <<'EOF'
[connection]
wifi.powersave = 2
EOF
chmod 644 "$R/etc/NetworkManager/conf.d/20-wifi-powersave-off.conf"

# 5) Russian keyboard layout (us,ru) with Alt+Shift toggle.
#    - /etc/default/keyboard for X11/console tools;
#    - Xfce keyboard-layout xfconf channel for the kali user.
install -d -m 755 "$R/etc/default"
cat > "$R/etc/default/keyboard" <<'EOF'
# KEYBOARD CONFIGURATION FILE
XKBMODEL="pc105"
XKBLAYOUT="us,ru"
XKBVARIANT=""
XKBOPTIONS="grp:alt_shift_toggle"
BACKSPACE="guess"
EOF
chmod 644 "$R/etc/default/keyboard"

uid=$(chroot "$R" id -u "$USER_NAME")
gid=$(chroot "$R" id -g "$USER_NAME")
xdir="$R/home/$USER_NAME/.config/xfce4/xfconf/xfce-perchannel-xml"
install -d -m 755 "$xdir"
cat > "$xdir/keyboard-layout.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>

<channel name="keyboard-layout" version="1.0">
  <property name="Default" type="empty">
    <property name="XkbDisable" type="bool" value="false"/>
    <property name="XkbModel" type="string" value="pc105"/>
    <property name="XkbLayout" type="string" value="us,ru"/>
    <property name="XkbVariant" type="string" value=","/>
    <property name="XkbOptions" type="string" value="grp:alt_shift_toggle"/>
  </property>
</channel>
EOF
chmod 644 "$xdir/keyboard-layout.xml"
chown -R "$uid:$gid" "$R/home/$USER_NAME/.config"

# 6) Original OnePlus Pad 2 Smart Keyboard (pogo pins + touchpad, KA026_A_1.5.2):
#    use the synaptics Xorg driver for laptop-style touchpad behaviour:
#    one-finger tap = left click, bottom-right corner tap = right click,
#    two-finger drag = scroll, two/three-finger taps disabled.
install -d -m 755 "$R/etc/X11/xorg.conf.d"
cat > "$R/etc/X11/xorg.conf.d/80-oneplus-pogo-touchpad.conf" <<'EOF'
# OnePlus Pad 2 Smart Keyboard Touchpad (OPK2402, pogo pins).
# Laptop-style: one-finger tap = left click, bottom-right corner tap = right
# click, two-finger drag = scroll, two/three-finger taps disabled.
Section "InputClass"
    Identifier "OnePlus Pad 2 Smart Keyboard Touchpad"
    MatchIsTouchpad "on"
    MatchProduct "OnePlus Pad Smart Keyboard Touchpad"
    Driver "synaptics"
    Option "ClickPad" "1"
    Option "TapButton1" "1"
    Option "TapButton2" "0"
    Option "TapButton3" "0"
    Option "RBCornerButton" "3"
    Option "RTCornerButton" "0"
    Option "LBCornerButton" "0"
    Option "LTCornerButton" "0"
    Option "VertTwoFingerScroll" "1"
    Option "HorizTwoFingerScroll" "1"
    Option "VertEdgeScroll" "0"
    Option "HorizEdgeScroll" "0"
    Option "TapAndDragGesture" "1"
    Option "PalmDetect" "0"
    Option "SoftButtonAreas" "50% 0 82% 0 0 0 0 0"
    Option "MinSpeed" "1.1"
    Option "MaxSpeed" "1.95"
    Option "AccelFactor" "0.07"
EndSection
EOF
chmod 644 "$R/etc/X11/xorg.conf.d/80-oneplus-pogo-touchpad.conf"

# 7) Desktop appearance and Onboard: old Pad 2 Xfce config (2x scaling,
#    DPI 110, panel with launchers, wallpaper, qterminal, autostart),
#    xfw4m theme PNGs scaled 2x (original kept as Kali-Dark.orig),
#    QT_SCALE_FACTOR=2, and the Onboard tray guard user service.
install -d -m 755 "$R/usr/local/bin"
install -m 755 "$ASSETS/onboard-panel-guard.sh" "$R/usr/local/bin/onboard-panel-guard.sh"
install -d -m 755 "$R/usr/share/glib-2.0/schemas"
install -m 644 "$ASSETS/99-pad2-kali.gschema.override" \
  "$R/usr/share/glib-2.0/schemas/99-pad2-kali.gschema.override"
if [ -x "$R/usr/bin/glib-compile-schemas" ]; then
  chroot "$R" glib-compile-schemas /usr/share/glib-2.0/schemas
fi

home="$R/home/$USER_NAME"
install -d -m 755 "$home"
cp -a "$ASSETS/home/." "$home/"
install -d -m 755 "$home/.config/systemd/user/default.target.wants"
install -m 644 "$ASSETS/onboard-panel-guard.service" \
  "$home/.config/systemd/user/onboard-panel-guard.service"
ln -sfn ../onboard-panel-guard.service \
  "$home/.config/systemd/user/default.target.wants/onboard-panel-guard.service"

if [ -d "$R/usr/share/themes/Kali-Dark/xfwm4" ]; then
  if [ ! -d "$R/usr/share/themes/Kali-Dark.orig" ]; then
    cp -a "$R/usr/share/themes/Kali-Dark" "$R/usr/share/themes/Kali-Dark.orig"
  fi
  rm -rf "$R/usr/share/themes/Kali-Dark/xfwm4"
  cp -a "$R/usr/share/themes/Kali-Dark.orig/xfwm4" "$R/usr/share/themes/Kali-Dark/xfwm4"
  if [ -x "$R/usr/bin/mogrify" ]; then
    chroot "$R" sh -c "find /usr/share/themes/Kali-Dark/xfwm4 -maxdepth 1 -name '*.png' -print0 | xargs -0 -r mogrify -resize 200%"
  fi
  # mogrify may create files with 0600 permissions; xfwm4 runs as the user
  find "$R/usr/share/themes/Kali-Dark/xfwm4" -maxdepth 1 -name '*.png' -exec chmod 644 {} +
fi
install -d -m 755 "$R/etc"
touch "$R/etc/environment"
grep -qx 'QT_SCALE_FACTOR=2' "$R/etc/environment" || echo 'QT_SCALE_FACTOR=2' >> "$R/etc/environment"

# 8) Miracast: patched gnome-network-displays (1080p30 / 4096 kbit/s defaults),
#    launcher, desktop + panel launchers, NetworkManager polkit rule.
install -d -m 755 "$R/opt/pad2-miracast/bin" "$R/usr/share/applications" \
  "$R/etc/polkit-1/rules.d" "$home/Desktop"
install -m 755 "$ASSETS/gnome-network-displays" \
  "$R/opt/pad2-miracast/bin/gnome-network-displays"
install -m 755 "$ASSETS/pad2-miracast" "$R/usr/local/bin/pad2-miracast"
install -m 644 "$ASSETS/miracast.desktop" "$R/usr/share/applications/miracast.desktop"
install -m 755 "$ASSETS/miracast.desktop" "$home/Desktop/miracast.desktop"
install -m 644 "$ASSETS/50-nm-kali.rules" "$R/etc/polkit-1/rules.d/50-nm-kali.rules"
install -m 644 "$ASSETS/50-nm-wifi-scan-kali.rules" "$R/etc/polkit-1/rules.d/50-nm-wifi-scan-kali.rules"

chown -R "$uid:$gid" "$home"

# 8b) Camera stack (Osilvfe 7.4 kernel + libcamera), boot splash service and
#     panel refresh. Proprietary binaries/firmware/modules are staged by the
#     build workflow as $ASSETS/camera-stack/{opt,...} from the private release;
#     they are never committed to this public repository.
install -d -m 755 "$R/opt/caihong-camera-test/camera" \
  "$R/opt/caihong-camera-test/scripts" "$R/usr/local/bin" \
  "$R/usr/share/applications" "$home/Desktop" "$R/etc/ld.so.conf.d" \
  "$R/etc/systemd/system/sysinit.target.wants"
if [ -d "$ASSETS/camera-stack/opt" ]; then
  cp -a "$ASSETS/camera-stack/opt/." "$R/opt/"
fi
# Public-source libcamera (built by scripts/build-libcamera-caihong.sh in CI) takes
# precedence over any prebuilt copy from camera-stack.tar.gz.
if [ -d "$ASSETS/camera-libcamera/opt" ]; then
  cp -a "$ASSETS/camera-libcamera/opt/." "$R/opt/"
fi
# BPS-compatible ICP firmware and striping tables into rootfs /usr/lib/firmware.
# initramfs init merges rootfs /usr/lib/firmware into the runtime firmware tmpfs
# (its own /lib/firmware has no CAMERA_ICP.mbn or striping tables, so these win).
if [ -d "$ASSETS/camera-firmware/qcom" ]; then
  install -d -m 755 "$R/usr/lib/firmware"
  cp -a "$ASSETS/camera-firmware/." "$R/usr/lib/firmware/"
fi
cat > "$R/usr/local/bin/camera-preview" <<'EOF'
#!/bin/sh
export LD_LIBRARY_PATH=/opt/caihong-camera-test/camera/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
export GST_PLUGIN_PATH=/opt/caihong-camera-test/camera/lib/gstreamer-1.0${GST_PLUGIN_PATH:+:$GST_PLUGIN_PATH}
exec gst-launch-1.0 libcamerasrc camera-name=/base/soc@0/cci@ac15000/i2c-bus@0/camera@10 ! video/x-raw,width=1632,height=1224 ! queue ! videoconvert ! videoflip method=rotate-180 ! queue ! xvimagesink
EOF
cat > "$R/usr/local/bin/camera-preview-rear" <<'EOF'
#!/bin/sh
export LD_LIBRARY_PATH=/opt/caihong-camera-test/camera/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
export GST_PLUGIN_PATH=/opt/caihong-camera-test/camera/lib/gstreamer-1.0${GST_PLUGIN_PATH:+:$GST_PLUGIN_PATH}
exec gst-launch-1.0 libcamerasrc camera-name=/base/soc@0/cci@ac15000/i2c-bus@1/camera@36 ! video/x-raw,width=2104,height=1560 ! queue ! videoconvert ! videoflip method=rotate-180 ! queue ! xvimagesink
EOF
chmod 755 "$R/usr/local/bin/camera-preview" "$R/usr/local/bin/camera-preview-rear"
install -m 755 "$ASSETS/camera-switch.py" "$R/opt/caihong-camera-test/camera-switch.py"
install -m 644 "$ASSETS/camera-modules.list" "$R/opt/caihong-camera-test/caihong-modules.list"
install -m 644 "$ASSETS/camera-modules-late.list" "$R/opt/caihong-camera-test/caihong-modules-late.list"
install -m 755 "$ASSETS/kernel-compat.sh" "$R/opt/caihong-camera-test/scripts/kernel-compat.sh"
install -m 755 "$ASSETS/late-modules.sh" "$R/opt/caihong-camera-test/scripts/late-modules.sh"
install -m 644 "$ASSETS/caihong-late-modules.service" \
  "$R/etc/systemd/system/caihong-late-modules.service"
ln -sfn /etc/systemd/system/caihong-late-modules.service \
  "$R/etc/systemd/system/multi-user.target.wants/caihong-late-modules.service"
install -m 755 "$ASSETS/camera-switch" "$R/usr/local/bin/camera-switch"
install -m 755 "$ASSETS/cam-caihong" "$R/usr/local/bin/cam-caihong"
install -m 755 "$ASSETS/gst-camera" "$R/usr/local/bin/gst-camera"
install -m 755 "$ASSETS/gst-camera-inspect" "$R/usr/local/bin/gst-camera-inspect"
install -m 755 "$ASSETS/caihong-panel-refresh" "$R/usr/local/bin/caihong-panel-refresh"
install -m 644 "$ASSETS/camera.desktop" "$R/usr/share/applications/camera.desktop"
install -m 755 "$ASSETS/camera.desktop" "$home/Desktop/camera.desktop"
install -m 644 "$ASSETS/caihong-kernel-compat.service" \
  "$R/etc/systemd/system/caihong-kernel-compat.service"
ln -sfn /etc/systemd/system/caihong-kernel-compat.service \
  "$R/etc/systemd/system/sysinit.target.wants/caihong-kernel-compat.service"
# Boot splash repaint (msm stride 12032) early in sysinit + no VT switch to VT7 in X.
install -m 755 "$ASSETS/caihong-splash-fb" "$R/usr/local/sbin/caihong-splash-fb"
install -m 755 "$ASSETS/x-boot-splash" "$R/usr/local/sbin/x-boot-splash"
install -m 755 "$ASSETS/caihong-x-watch.py" "$R/usr/local/sbin/caihong-x-watch.py"
install -m 644 "$ASSETS/caihong-splash.service" \
  "$R/etc/systemd/system/caihong-splash.service"
install -d -m 755 "$R/etc/systemd/system/multi-user.target.wants" \
  "$R/etc/systemd/system/sysinit.target.wants" "$R/usr/share/caihong"
ln -sfn /etc/systemd/system/caihong-splash.service \
  "$R/etc/systemd/system/sysinit.target.wants/caihong-splash.service"
# The 7.3-only skin-temperature stack (caihong-shell-back waits up to 90 s
# for the missing shell_temp attribute, blocking multi-user.target). Mask it
# for the 7.4 Osilvfe kernel.
for u in caihong-shell-back.service caihong-skin-control.service; do
  if [ -f "$R/etc/systemd/system/$u" ] && [ ! -L "$R/etc/systemd/system/$u" ]; then
    mv "$R/etc/systemd/system/$u" "$R/etc/systemd/system/$u.disabled-for-7.4"
  fi
  rm -f "$R/etc/systemd/system/$u" \
    "$R/etc/systemd/system/multi-user.target.wants/$u"
  ln -sfn /dev/null "$R/etc/systemd/system/$u"
done
ln -sfn /dev/null "$R/etc/systemd/system/systemd-vconsole-setup.service"
# Keep Plymouth out of the handoff (it only added a ~1.3 s deactivate stall and black frames),
# and mask legacy boot helpers that grab the screen or screenshot X with xwd during splash.
for u in plymouth.service plymouth-start.service plymouth-quit.service \
         plymouth-quit-wait.service plymouth-read-write.service caihong-plymouth.service \
         caihong-boot-snapshots.service fb-keepopen.service; do
  rm -f "$R/etc/systemd/system/$u" \
    "$R/etc/systemd/system/sysinit.target.wants/$u" \
    "$R/etc/systemd/system/multi-user.target.wants/$u" \
    "$R/etc/systemd/system/graphical.target.wants/$u"
  ln -s /dev/null "$R/etc/systemd/system/$u"
done
rm -f "$R/etc/systemd/system/getty.target.wants/getty@tty1.service"
if [ -f "$R/opt/caihong-camera-test/splash.raw" ]; then
  install -m 644 "$R/opt/caihong-camera-test/splash.raw" "$R/usr/share/caihong/splash.raw"
fi
# Pre-bake packed BGRX rows (3000*4 bytes) from the same splash.raw so X root shows the exact same picture.
if [ -f "$R/usr/share/caihong/splash.raw" ]; then
  python3 - "$R/usr/share/caihong/splash.raw" \
    "$R/usr/share/caihong/root-splash-3000x2120.bgrx" <<'EOF_BGRX'
import sys

src, dst = sys.argv[1], sys.argv[2]
w, h = 3000, 2120
packed = w * 4
stride = 12032
data = open(src, 'rb').read()
out = bytearray(packed * h)
if len(data) >= stride * h:
    src_stride = stride
else:
    src_stride = min(len(data) // h if h and len(data) >= h else packed, packed)
for y in range(h):
    off = y * src_stride
    row = data[off:off + packed]
    if len(row) < packed:
        row = row + b'\x00' * (packed - len(row))
    out[y * packed:(y + 1) * packed] = row
with open(dst, 'wb') as f:
    f.write(out)
EOF_BGRX
  chmod 644 "$R/usr/share/caihong/root-splash-3000x2120.bgrx"
fi
if [ -f "$ASSETS/patch-pogo-keys.py" ] && [ -f "$R/opt/caihong-camera-test/modules-7.4/7.4.0-g13eb708bbb65/kernel/drivers/input/keyboard/oneplus_pogo.ko" ]; then
  python3 "$ASSETS/patch-pogo-keys.py" \
    "$R/opt/caihong-camera-test/modules-7.4/7.4.0-g13eb708bbb65/kernel/drivers/input/keyboard/oneplus_pogo.ko" || true
fi
echo /opt/caihong-camera-test/camera/lib > "$R/etc/ld.so.conf.d/caihong-camera-test.conf"
if [ -x "$R/sbin/ldconfig" ]; then
  chroot "$R" ldconfig >/dev/null 2>&1 || true
fi
# Keep the camera launcher on the desktop; legacy preview icons are not installed.
rm -f "$home/Desktop/camera-preview.desktop" "$home/Desktop/camera-preview-rear.desktop"
chown "$uid:$gid" "$home/Desktop" "$home/Desktop/camera.desktop"
chmod 644 "$R/etc/ld.so.conf.d/caihong-camera-test.conf"

# 9) NetworkManager must start at boot (Wi-Fi, 5 GHz profiles and Miracast P2P).
chroot "$R" systemctl enable NetworkManager.service >/dev/null 2>&1 || true

echo "kali rootfs hook: user=$USER_NAME autologin=enabled tweaks=brightness-50,udev,rtw88-usb2,wifi-powersave-off,keyboard-ru,touchpad-synaptics,miracast,onboard-guard,hidpi-xfce,theme-scale,qt-scale,camera,panel-refresh,splash"
