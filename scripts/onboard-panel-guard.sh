#!/bin/bash
# Restart Onboard when xfce4-panel restarts so its legacy XEmbed tray icon
# re-registers (Onboard does not re-dock into a new panel systray by itself).
# Preserve whether the on-screen keyboard was visible; retry until the tray
# icon is really embedded, not left at 0,0.
set -u
export DISPLAY="${DISPLAY:-:0}"
export XAUTHORITY="${XAUTHORITY:-$HOME/.Xauthority}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"

LOCK="$XDG_RUNTIME_DIR/onboard-panel-guard.lock"
exec 9>"$LOCK" || exit 0
flock -n 9 || exit 0

keyboard_visible() {
  local wid
  for wid in $(xwininfo -root -tree 2>/dev/null | awk '/"Onboard": \("onboard" "Onboard"\)/ {print $1}'); do
    if xwininfo -id "$wid" 2>/dev/null | grep -q 'Map State: IsViewable'; then
      return 0
    fi
  done
  return 1
}

tray_icon_ok() {
  local wid x
  for wid in $(xwininfo -root -tree 2>/dev/null | awk '/"onboard": \("onboard" "Onboard"\)/ {print $1}'); do
    xwininfo -id "$wid" 2>/dev/null | grep -q 'Map State: IsViewable' || continue
    x=$(xwininfo -id "$wid" 2>/dev/null | awk '/Absolute upper-left X:/ {print $4; exit}')
    case "$x" in ''|*[!0-9]*) continue ;; esac
    if [ "$x" -gt 0 ]; then
      return 0
    fi
  done
  return 1
}

hide_onboard() {
  local i
  for i in 1 2 3 4 5; do
    if gdbus call --session --dest org.onboard.Onboard \
      --object-path /org/onboard/Onboard/Keyboard \
      --method org.onboard.Onboard.Keyboard.Hide >/dev/null 2>&1; then
      return 0
    fi
    sleep 0.5
  done
  return 0
}

restart_onboard() {
  local was_visible=0 attempt
  keyboard_visible && was_visible=1
  # Let the new panel finish starting its systray plugin before Onboard docks.
  sleep 3
  for attempt in 1 2 3 4; do
    pkill -u "$(id -u)" -f '^/usr/bin/python3 /usr/bin/onboard' 2>/dev/null || true
    sleep 0.5
    setsid /usr/bin/onboard --not-show-in=GNOME,Unity >/dev/null 2>&1 < /dev/null &
    sleep 2
    if tray_icon_ok; then
      break
    fi
    sleep 2
  done
  if [ "$was_visible" = 0 ]; then
    hide_onboard
  fi
}

last_panel="$(pgrep -n -x xfce4-panel 2>/dev/null || true)"
while sleep 2; do
  cur_panel="$(pgrep -n -x xfce4-panel 2>/dev/null || true)"
  [ -z "$cur_panel" ] && continue
  if [ "$cur_panel" != "$last_panel" ]; then
    last_panel="$cur_panel"
    restart_onboard
    last_panel="$(pgrep -n -x xfce4-panel 2>/dev/null || true)"
  fi
done
