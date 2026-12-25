#!/usr/bin/env bash
# Read-only post-install health check for Kali Linux on OnePlus Pad 2 (OPD2403).
# Run on the tablet:   bash tools/post-install-check.sh
# (sudo is recommended so that dmesg is readable: sudo bash tools/post-install-check.sh)
set -uo pipefail

pass=0; fail=0; warn=0
ok()   { echo "  [OK]   $1"; pass=$((pass + 1)); }
bad()  { echo "  [FAIL] $1"; fail=$((fail + 1)); }
note() { echo "  [WARN] $1"; warn=$((warn + 1)); }

has_grep() { grep -Fq -- "$2" "$1" 2>/dev/null; }

USER_NAME=${KALI_USER:-${SUDO_USER:-kali}}
[ "$USER_NAME" = "root" ] && USER_NAME=kali

echo "== Kali on OnePlus Pad 2 — post-install check =="
echo "kernel: $(uname -r)"

echo "-- kernel --"
case "$(uname -r)" in
  *caihong*|7.4.0-g13eb708bbb65) ok "kernel is a caihong/Osilvfe camera build: $(uname -r)" ;;
  *) bad "unexpected kernel: $(uname -r) (expected *caihong* or 7.4.0-g13eb708bbb65)" ;;
esac

echo "-- brightness --"
state=$(systemctl is-enabled brightness-init.service 2>/dev/null || true)
[ "$state" = "enabled" ] && ok "brightness-init.service enabled" || bad "brightness-init.service is '$state' (expected enabled)"
state=$(systemctl is-enabled systemd-backlight@backlight:ktz8866-backlight.service 2>/dev/null || true)
[ "$state" = "masked" ] && ok "systemd-backlight@ktz8866 is masked" || bad "systemd-backlight@ktz8866 is '$state' (expected masked)"
bl=/sys/class/backlight/ktz8866-backlight
if [ -r "$bl/brightness" ] && [ -r "$bl/max_brightness" ]; then
  val=$(cat "$bl/brightness" 2>/dev/null || echo "?")
  max=$(cat "$bl/max_brightness" 2>/dev/null || echo "?")
  echo "  [INFO] current brightness: $val/$max (brightness-init sets 30 % at boot)"
  [ "$val" != "0" ] && ok "backlight is on" || bad "backlight brightness is 0"
else
  bad "backlight $bl not found"
fi

echo "-- baked Pad 2 settings --"
if has_grep /etc/udev/rules.d/70-rtl8xxxu-name.rules 'NAME="wlanusb"'; then
  ok "udev rule rtl8xxxu -> wlanusb"
else
  bad "missing udev rule 70-rtl8xxxu-name.rules"
fi
if has_grep /etc/udev/rules.d/70-rtw88-name.rules 'NAME="wlanac"' && has_grep /etc/udev/rules.d/70-rtw88-name.rules 'NAME="wlanac2"'; then
  ok "udev rules rtw88 -> wlanac / wlanac2"
else
  bad "missing udev rules 70-rtw88-name.rules"
fi
if has_grep /etc/modprobe.d/rtw88-usb-usb2.conf 'switch_usb_mode=0'; then
  ok "rtw88 USB2 mode configured (switch_usb_mode=0)"
else
  bad "missing /etc/modprobe.d/rtw88-usb-usb2.conf (switch_usb_mode=0)"
fi
if has_grep /etc/NetworkManager/conf.d/20-wifi-powersave-off.conf 'wifi.powersave = 2'; then
  ok "Wi-Fi powersave off configured"
else
  bad "missing /etc/NetworkManager/conf.d/20-wifi-powersave-off.conf"
fi

echo "-- keyboard --"
if has_grep /etc/default/keyboard 'XKBLAYOUT="us,ru"' && has_grep /etc/default/keyboard 'grp:alt_shift_toggle'; then
  ok "/etc/default/keyboard: us,ru + Alt+Shift"
else
  bad "/etc/default/keyboard does not contain us,ru + grp:alt_shift_toggle"
fi
xkb="/home/$USER_NAME/.config/xfce4/xfconf/xfce-perchannel-xml/keyboard-layout.xml"
if [ -r "$xkb" ] && grep -Fq 'value="us,ru"' "$xkb" && grep -Fq 'value="grp:alt_shift_toggle"' "$xkb"; then
  ok "Xfce keyboard-layout.xml present"
else
  note "Xfce keyboard-layout.xml not found for user $USER_NAME: $xkb"
fi

echo "-- original Smart Keyboard touchpad --"
tp=/etc/X11/xorg.conf.d/80-oneplus-pogo-touchpad.conf
if [ -r "$tp" ] && has_grep "$tp" 'Driver "synaptics"' && has_grep "$tp" 'Option "RBCornerButton" "3"' && has_grep "$tp" 'Option "TapButton2" "0"'; then
  ok "synaptics touchpad config present (tap=left, bottom-right corner=right, multi-finger taps off)"
else
  bad "missing or incomplete $tp"
fi
if grep -qs '^oneplus_pogo_kbd ' /proc/modules; then
  ok "oneplus-pogo-kbd module loaded"
else
  note "oneplus-pogo-kbd module is not loaded (keyboard may be detached)"
fi
if command -v xinput >/dev/null 2>&1; then
  if xinput list --name-only 2>/dev/null | grep -Fq 'OnePlus Pad Smart Keyboard Touchpad'; then
    ok "Smart Keyboard touchpad input device present"
  else
    note "Smart Keyboard touchpad not found (keyboard not attached or running over SSH without DISPLAY)"
  fi
fi

echo "-- camera / visual --"
for f in /usr/local/bin/camera-switch /opt/caihong-camera-test/camera-switch.py \
         /opt/caihong-camera-test/camera/lib/libcamera.so.0.7.2 \
         /opt/caihong-camera-test/camera/lib/gstreamer-1.0/libgstlibcamera.so \
         /usr/lib/firmware/qcom/sm8650/CAMERA_ICP.mbn \
         /usr/lib/firmware/qcom/sm8650/bps-striping-bggr10-nv12-1632x1224.bin \
         /usr/lib/firmware/qcom/sm8650/bps-striping-bggr10-nv12-2104x1560.bin \
         /usr/share/applications/camera.desktop \
         "/home/$USER_NAME/Desktop/camera.desktop" \
         /usr/local/bin/caihong-panel-refresh; do
  if [ -s "$f" ]; then
    ok "camera/display file present: $f"
  else
    bad "missing camera/display file: $f"
  fi
done
if dpkg -s gstreamer1.0-gtk3 >/dev/null 2>&1; then
  ok "gstreamer1.0-gtk3 package installed"
else
  bad "gstreamer1.0-gtk3 package is not installed (camera app needs gtksink)"
fi
case "$(uname -r)" in
  *caihong*|7.4.0-g13eb708bbb65)
  for m in qcom_camera_icp sc1320cs sc820cs gt9772; do
    if grep -qs "^${m} " /proc/modules; then
      ok "camera module loaded: $m"
    else
      note "camera module not loaded: $m (open the Camera app; modules ship inside initramfs)"
    fi
  done
  ;;
esac

echo "-- boot splash / desktop --"
for f in /usr/local/sbin/caihong-splash-fb /etc/systemd/system/caihong-splash.service \
         /usr/share/caihong/splash.raw; do
  if [ -s "$f" ]; then
    ok "splash file present: $f"
  else
    bad "missing splash file: $f"
  fi
done
state=$(systemctl is-enabled caihong-splash.service 2>/dev/null || true)
[ "$state" = "enabled" ] && ok "caihong-splash.service enabled" || bad "caihong-splash.service is '$state' (expected enabled)"
state=$(systemctl is-active caihong-splash.service 2>/dev/null || true)
[ "$state" = "active" ] && ok "caihong-splash.service active (splash painted)" || note "caihong-splash.service is '$state'"
bl=/sys/class/backlight/ktz8866-backlight
if [ -r "$bl/brightness" ] && [ -r "$bl/max_brightness" ]; then
  val=$(cat "$bl/brightness" 2>/dev/null || echo 0)
  max=$(cat "$bl/max_brightness" 2>/dev/null || echo 0)
  if [ "$max" -gt 0 ] 2>/dev/null && [ "$val" -ge $((max * 3 / 10)) ] 2>/dev/null; then
    ok "backlight brightness $val/$max (>= 30 %)"
  else
    note "backlight brightness is low: $val/$max"
  fi
fi

echo "-- Miracast --"
for f in /usr/local/bin/pad2-miracast /opt/pad2-miracast/bin/gnome-network-displays \
         /usr/share/applications/miracast.desktop /etc/polkit-1/rules.d/50-nm-kali.rules \
         "/home/$USER_NAME/Desktop/miracast.desktop"; do
  if [ -s "$f" ]; then
    ok "Miracast file present: $f"
  else
    bad "missing Miracast file: $f"
  fi
done
if has_grep /usr/local/bin/pad2-miracast '1920x1080@30' && has_grep /usr/local/bin/pad2-miracast '4096'; then
  ok "pad2-miracast defaults: 1920x1080@30 / 4096 kbit/s"
else
  bad "pad2-miracast wrapper does not contain expected quality defaults"
fi
if dpkg -s gnome-network-displays >/dev/null 2>&1; then
  ok "gnome-network-displays package installed"
else
  bad "gnome-network-displays package is not installed"
fi
panel="/home/$USER_NAME/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
if [ -r "$panel" ] && grep -Fq 'value="2400"' "$panel" && grep -Fq 'miracast.desktop' "$panel"; then
  ok "Xfce panel Miracast launcher configured"
else
  note "Xfce panel launcher 2400 not found in $panel"
fi

echo "-- Onboard --"
for f in /usr/local/bin/onboard-panel-guard.sh \
         "/home/$USER_NAME/.config/autostart/onboard.desktop" \
         "/home/$USER_NAME/.config/systemd/user/onboard-panel-guard.service"; do
  if [ -s "$f" ]; then
    ok "Onboard file present: $f"
  else
    bad "missing Onboard file: $f"
  fi
done
if dpkg -s onboard >/dev/null 2>&1; then
  ok "onboard package installed"
else
  bad "onboard package is not installed"
fi

echo "-- X11 appearance / keyboard --"
if [ -f /usr/lib/xorg/modules/input/libinput_drv.so ]; then
  ok "xserver-xorg-input-libinput installed (Smart Keyboard keys work)"
else
  bad "libinput X driver missing (keyboard is ignored by Xorg)"
fi
xs="/home/$USER_NAME/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
if [ -r "$xs" ] && grep -Fq 'WindowScalingFactor" type="int" value="2"' "$xs" && grep -Fq 'DPI" type="int" value="110"' "$xs"; then
  ok "Xfce HiDPI config: 2x scaling, DPI 110"
else
  note "Xfce HiDPI xsettings.xml not found/configured for $USER_NAME"
fi
if has_grep /etc/environment 'QT_SCALE_FACTOR=2'; then
  ok "/etc/environment: QT_SCALE_FACTOR=2"
else
  note "/etc/environment has no QT_SCALE_FACTOR=2"
fi
if [ -d /usr/share/themes/Kali-Dark.orig ] && [ -f /usr/share/themes/Kali-Dark/xfwm4/close-active.png ]; then
  dims=$(identify -format '%wx%h' /usr/share/themes/Kali-Dark/xfwm4/close-active.png 2>/dev/null || true)
  if [ "$dims" = "40x40" ]; then
    ok "Kali-Dark xfwm4 buttons scaled to 40x40 (original in Kali-Dark.orig)"
  else
    note "Kali-Dark xfwm4 close button is ${dims:-unknown}, expected 40x40"
  fi
else
  note "Kali-Dark.orig / scaled xfwm4 theme not found"
fi
if has_grep /etc/polkit-1/rules.d/50-nm-wifi-scan-kali.rules 'org.freedesktop.NetworkManager.wifi.scan'; then
  ok "polkit wifi scan rule present"
else
  note "missing /etc/polkit-1/rules.d/50-nm-wifi-scan-kali.rules"
fi

echo "-- RTC / time persistence --"
if [ -x /usr/libexec/caihong-rtc-offset ]; then
  ok "caihong-rtc-offset helper present"
else
  bad "missing /usr/libexec/caihong-rtc-offset"
fi
state=$(systemctl is-enabled caihong-rtc-offset.service 2>/dev/null || true)
[ "$state" = "enabled" ] && ok "caihong-rtc-offset.service enabled (restore on boot, save on stop)" || bad "caihong-rtc-offset.service is '$state' (expected enabled)"
state=$(systemctl is-enabled caihong-rtc-offset-save.timer 2>/dev/null || true)
[ "$state" = "enabled" ] && ok "caihong-rtc-offset-save.timer enabled (periodic NTP-synced save)" || bad "caihong-rtc-offset-save.timer is '$state' (expected enabled)"
if [ -r /sys/class/rtc/rtc0/since_epoch ]; then
  ok "PMK8550 RTC epoch readable read-only"
else
  note "PMK8550 RTC epoch not readable: /sys/class/rtc/rtc0/since_epoch"
fi
if [ -r /var/lib/caihong-rtc/offset ]; then
  off=$(tr -d '[:space:]' < /var/lib/caihong-rtc/offset 2>/dev/null || true)
  case "$off" in
    ''|*[!0-9-]*) bad "saved RTC offset is not an integer: '$off'" ;;
    *) ok "saved RTC offset present: ${off}s" ;;
  esac
else
  note "saved RTC offset not written yet: /var/lib/caihong-rtc/offset"
fi
if command -v timedatectl >/dev/null 2>&1; then
  sync_state=$(timedatectl show -p NTPSynchronized --value 2>/dev/null || true)
  [ "$sync_state" = "yes" ] && ok "system clock is NTP-synchronized" || note "system clock is not NTP-synchronized yet"
  tz=$(timedatectl show -p Timezone --value 2>/dev/null || true)
  [ "$tz" = "Europe/Moscow" ] && ok "timezone is Europe/Moscow (MSK)" || note "timezone is '$tz' (expected Europe/Moscow)"
fi

echo "-- boot log noise --"
dmesg_out=$(dmesg 2>/dev/null || true)
if [ -z "$dmesg_out" ]; then
  note "dmesg is not readable; run with sudo to check quiet boot messages"
else
  for pat in 'timing engines did not stop' 'bootloader display NOT stopped' 'unbalanced disables' 'Failed to disable vsn' 'dsi_err_worker'; do
    c=$(printf '%s\n' "$dmesg_out" | grep -c -- "$pat" || true)
    [ "$c" -eq 0 ] && ok "dmesg: no '$pat'" || bad "dmesg: '$pat' found ($c)"
  done
fi

echo "-- network / Bluetooth --"
if [ -d /sys/class/net/wlan0 ]; then
  link=$(iw dev wlan0 link 2>/dev/null || true)
  if printf '%s\n' "$link" | grep -q '^Connected'; then
    ssid=$(printf '%s\n' "$link" | awk -F': ' '/SSID:/{print $2; exit}')
    freq=$(printf '%s\n' "$link" | awk -F': ' '/freq:/{print $2; exit}')
    ok "wlan0 (built-in ath12k) connected: SSID '$ssid', ${freq} MHz"
  else
    note "wlan0 exists but is not connected"
  fi
  if command -v iw >/dev/null 2>&1; then
    ps=$(iw dev wlan0 get power_save 2>/dev/null || true)
    case "$ps" in
      *off*) ok "wlan0 power_save off" ;;
      *on*) note "wlan0 power_save is on ($ps)" ;;
      *) note "could not read wlan0 power_save" ;;
    esac
  fi
else
  bad "wlan0 not found"
fi
for iface in wlanac wlanac2 wlanusb; do
  if [ -d "/sys/class/net/$iface" ]; then
    ok "USB dongle interface present: $iface"
  else
    echo "  [INFO] $iface not present (dongle not plugged in)"
  fi
done
hci_count=$(find /sys/class/bluetooth -maxdepth 1 -name 'hci*' 2>/dev/null | wc -l)
[ "$hci_count" -gt 0 ] && ok "Bluetooth controller(s) present: $hci_count" || note "no Bluetooth controllers found"

echo
echo "== summary: $pass OK, $fail FAIL, $warn WARN =="
if [ "$fail" -ne 0 ]; then
  echo "Some checks failed — compare with docs/FULL.ru.md / docs/FULL.en.md and the GitHub workflow logs."
  exit 1
fi
echo "All required checks passed."
