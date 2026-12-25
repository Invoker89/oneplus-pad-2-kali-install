#!/usr/bin/env bash
# Offline unit test for scripts/kali-rootfs-hook.sh: runs it against a fake
# rootfs directory with stub chroot/chown commands (no privileges, no tablet).
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

mkdir -p "$T/bin" "$T/root/etc/sudoers.d" "$T/root/etc/systemd/system" "$T/root/usr/local/sbin" "$T/root/usr/sbin"
printf '#!/bin/sh\nexit 0\n' > "$T/root/usr/sbin/lightdm"
chmod 755 "$T/root/usr/sbin/lightdm"
cat > "$T/bin/chroot" <<'EOF'
#!/usr/bin/env bash
root=$1
shift
case "${1:-}" in
  id) echo 1000 ;;
  *) exit 0 ;;
esac
EOF
cat > "$T/bin/chown" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$T/bin/chroot" "$T/bin/chown"

# A fake patched gnome-network-displays binary staged like the workflow does.
mkdir -p "$T/pad2-os"
printf '#!/bin/sh\necho fake-gnome-network-displays\n' > "$T/fake-gnd"
PATH="$T/bin:$PATH" bash "$ROOT_DIR/scripts/stage-kali-rootfs-assets.sh" \
  "$T/pad2-os" "$T/fake-gnd" >/dev/null
# Synthetic msm-stride splash.raw so the hook also stages the packed X root splash buffer.
mkdir -p "$T/pad2-os/rootfs/kali-assets/camera-stack/opt/caihong-camera-test"
python3 - "$T/pad2-os/rootfs/kali-assets/camera-stack/opt/caihong-camera-test/splash.raw" <<'EOF_SPLASH'
import sys
row, wrow, h = 12032, 12000, 2120
block = b'\x10\x20\x30\x00' * (wrow // 4) + b'\x00' * (row - wrow)
with open(sys.argv[1], 'wb') as f:
    f.write(block * h)
EOF_SPLASH
PATH="$T/bin:$PATH" bash "$ROOT_DIR/scripts/kali-rootfs-hook.sh" \
  "$T/root" "$T/pad2-os" >/dev/null

fail=0
expect() {
  local desc=$1
  shift
  if "$@" >/dev/null 2>&1; then
    echo "ok   $desc"
  else
    echo "FAIL $desc"
    fail=1
  fi
}

R="$T/root"
expect "brightness script executable" test -x "$R/usr/local/sbin/brightness-init.sh"
expect "brightness script sets 30%" grep -Fq 'max * 3 / 10' "$R/usr/local/sbin/brightness-init.sh"
expect "brightness-init.service exists" test -s "$R/etc/systemd/system/brightness-init.service"
expect "brightness service enabled" test "$(readlink "$R/etc/systemd/system/multi-user.target.wants/brightness-init.service")" = "../brightness-init.service"
expect "systemd-backlight masked" test "$(readlink "$R/etc/systemd/system/systemd-backlight@backlight:ktz8866-backlight.service")" = "/dev/null"
expect "udev rule rtl8xxxu -> wlanusb" grep -Fq 'NAME="wlanusb"' "$R/etc/udev/rules.d/70-rtl8xxxu-name.rules"
expect "udev rule rtw88 -> wlanac" grep -Fq 'NAME="wlanac"' "$R/etc/udev/rules.d/70-rtw88-name.rules"
expect "udev rule rtw88 -> wlanac2" grep -Fq 'NAME="wlanac2"' "$R/etc/udev/rules.d/70-rtw88-name.rules"
expect "modprobe rtw88 usb2 option" grep -Fq 'switch_usb_mode=0' "$R/etc/modprobe.d/rtw88-usb-usb2.conf"
expect "NetworkManager powersave off" grep -Fq 'wifi.powersave = 2' "$R/etc/NetworkManager/conf.d/20-wifi-powersave-off.conf"
expect "keyboard layout us,ru" grep -Fq 'XKBLAYOUT="us,ru"' "$R/etc/default/keyboard"
expect "keyboard option alt+shift" grep -Fq 'grp:alt_shift_toggle' "$R/etc/default/keyboard"
X="$R/home/kali/.config/xfce4/xfconf/xfce-perchannel-xml/keyboard-layout.xml"
expect "xfce keyboard-layout xml" test -s "$X"
expect "xfce keyboard-layout XkbLayout" grep -Fq 'value="us,ru"' "$X"
expect "xfce keyboard-layout XkbOptions" grep -Fq 'value="grp:alt_shift_toggle"' "$X"
XS="$R/home/kali/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
expect "xfce xsettings 2x scaling" grep -Fq 'WindowScalingFactor" type="int" value="2"' "$XS"
expect "xfce xsettings DPI 110" grep -Fq 'DPI" type="int" value="110"' "$XS"
expect "gtk double-click tuning restored" grep -Fq 'gtk-double-click-time=600' "$R/home/kali/.config/gtk-3.0/settings.ini"
expect "qterminal config restored" grep -Fq 'fontSize=12' "$R/home/kali/.config/qterminal.org/qterminal.ini"
expect "no-blank autostart restored" test -s "$R/home/kali/.config/autostart/caihong-no-blank.desktop"
expect "QT_SCALE_FACTOR=2 in /etc/environment" grep -Fq 'QT_SCALE_FACTOR=2' "$R/etc/environment"
expect "wifi scan polkit rule" grep -Fq 'org.freedesktop.NetworkManager.wifi.scan' "$R/etc/polkit-1/rules.d/50-nm-wifi-scan-kali.rules"
TP="$R/etc/X11/xorg.conf.d/80-oneplus-pogo-touchpad.conf"
expect "synaptics touchpad config exists" test -s "$TP"
expect "synaptics driver selected" grep -Fq 'Driver "synaptics"' "$TP"
expect "synaptics bottom-right corner right click" grep -Fq 'Option "RBCornerButton" "3"' "$TP"
expect "synaptics two/three finger taps disabled" grep -Fq 'Option "TapButton2" "0"' "$TP"
expect "synaptics two-finger scroll enabled" grep -Fq 'Option "VertTwoFingerScroll" "1"' "$TP"
expect "synaptics pointer speed tuned" grep -Fq 'Option "AccelFactor" "0.07"' "$TP"

# Camera app + panel refresh
CAPP="$R/opt/caihong-camera-test/camera-switch.py"
expect "camera app python present" test -s "$CAPP"
expect "camera app switches to rear camera" grep -Fq 'camera@36' "$CAPP"
expect "camera switch wrapper executable" test -x "$R/usr/local/bin/camera-switch"
expect "gst camera wrapper executable" test -x "$R/usr/local/bin/gst-camera"
expect "camera desktop shortcut" test -x "$R/home/kali/Desktop/camera.desktop"
expect "camera system desktop file" test -s "$R/usr/share/applications/camera.desktop"
expect "camera kernel compat service" test -s "$R/etc/systemd/system/caihong-kernel-compat.service"
expect "camera kernel compat enabled" test "$(readlink "$R/etc/systemd/system/sysinit.target.wants/caihong-kernel-compat.service")" = "/etc/systemd/system/caihong-kernel-compat.service"
expect "camera modules list contains early camera modules" grep -Fq 'qcom-camera-icp-bps' "$R/opt/caihong-camera-test/caihong-modules.list"
expect "late modules list exists" grep -Fq 'snd_soc_aw88261' "$R/opt/caihong-camera-test/caihong-modules-late.list"
expect "late modules service exists" test -s "$R/etc/systemd/system/caihong-late-modules.service"
expect "late modules service enabled" test "$(readlink "$R/etc/systemd/system/multi-user.target.wants/caihong-late-modules.service")" = "/etc/systemd/system/caihong-late-modules.service"
expect "ld.so config for camera libs" grep -Fq '/opt/caihong-camera-test/camera/lib' "$R/etc/ld.so.conf.d/caihong-camera-test.conf"
expect "panel refresh script executable (manual fallback)" test -x "$R/usr/local/bin/caihong-panel-refresh"
expect "no automatic panel-refresh blink at login" test ! -e "$R/home/kali/.config/autostart/caihong-panel-refresh.desktop"
expect "boot splash script executable" test -x "$R/usr/local/sbin/caihong-splash-fb"
expect "boot splash service exists" test -s "$R/etc/systemd/system/caihong-splash.service"
expect "boot splash service enabled early in sysinit" test "$(readlink "$R/etc/systemd/system/sysinit.target.wants/caihong-splash.service")" = "/etc/systemd/system/caihong-splash.service"
expect "boot splash service has no artificial sleep" grep -Fq 'WantedBy=sysinit.target' "$R/etc/systemd/system/caihong-splash.service"
expect "x-boot-splash root painter executable" test -x "$R/usr/local/sbin/x-boot-splash"
expect "caihong-x-watch helper executable" test -x "$R/usr/local/sbin/caihong-x-watch.py"
expect "packed root splash .bgrx staged" test "$(stat -c %s "$R/usr/share/caihong/root-splash-3000x2120.bgrx")" = "25440000"
expect "lightdm minimum-vt=1 set in [LightDM]" grep -Fq 'minimum-vt=1' "$R/etc/lightdm/lightdm.conf.d/20-boot-splash-root.conf"
expect "lightdm display-setup-script set" grep -Fq 'display-setup-script=/usr/local/sbin/x-boot-splash' "$R/etc/lightdm/lightdm.conf.d/20-boot-splash-root.conf"
expect "plymouth-start masked for splash handoff" test "$(readlink "$R/etc/systemd/system/plymouth-start.service")" = "/dev/null"
expect "caihong-plymouth masked for splash handoff" test "$(readlink "$R/etc/systemd/system/caihong-plymouth.service")" = "/dev/null"
expect "boot snapshotter masked for splash" test "$(readlink "$R/etc/systemd/system/caihong-boot-snapshots.service")" = "/dev/null"
expect "vconsole setup masked for quiet splash" test "$(readlink "$R/etc/systemd/system/systemd-vconsole-setup.service")" = "/dev/null"
expect "legacy 7.3 shell-back service masked" test "$(readlink "$R/etc/systemd/system/caihong-shell-back.service")" = "/dev/null"
expect "legacy 7.3 skin-control service masked" test "$(readlink "$R/etc/systemd/system/caihong-skin-control.service")" = "/dev/null"
expect "pogo key patch script staged" test -s "$T/pad2-os/rootfs/kali-assets/patch-pogo-keys.py"

# Onboard tray icon guard
expect "onboard guard script executable" test -x "$R/usr/local/bin/onboard-panel-guard.sh"
expect "onboard guard script restarts onboard" grep -Fq 'tray_icon_ok' "$R/usr/local/bin/onboard-panel-guard.sh"
expect "onboard autostart entry" test -s "$R/home/kali/.config/autostart/onboard.desktop"
expect "onboard user service" test -s "$R/home/kali/.config/systemd/user/onboard-panel-guard.service"
expect "onboard user service enabled" test "$(readlink "$R/home/kali/.config/systemd/user/default.target.wants/onboard-panel-guard.service")" = "../onboard-panel-guard.service"
expect "onboard starts minimized in tray" grep -Fq 'start-minimized=true' "$R/usr/share/glib-2.0/schemas/99-pad2-kali.gschema.override"

# Miracast
expect "miracast wrapper executable" test -x "$R/usr/local/bin/pad2-miracast"
expect "miracast wrapper default resolution" grep -Fq '1920x1080@30' "$R/usr/local/bin/pad2-miracast"
expect "miracast wrapper default bitrate" grep -Fq '4096' "$R/usr/local/bin/pad2-miracast"
expect "patched gnome-network-displays installed" test -x "$R/opt/pad2-miracast/bin/gnome-network-displays"
expect "miracast system desktop file" test -s "$R/usr/share/applications/miracast.desktop"
expect "miracast desktop shortcut" test -x "$R/home/kali/Desktop/miracast.desktop"
expect "miracast panel launcher file" test -s "$R/home/kali/.config/xfce4/panel/launcher-2400/miracast.desktop"
PANEL="$R/home/kali/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
expect "xfce panel config has plugin 2400" grep -Fq 'value="2400"' "$PANEL"
expect "xfce panel config launcher item" grep -Fq 'value="miracast.desktop"' "$PANEL"
expect "polkit NetworkManager rule for kali" grep -Fq 'org.freedesktop.NetworkManager.' "$R/etc/polkit-1/rules.d/50-nm-kali.rules"

if [ "$fail" -ne 0 ]; then
  echo "rootfs hook test: FAILED"
  exit 1
fi
echo "rootfs hook test: OK"
