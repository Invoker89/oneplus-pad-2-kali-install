#!/bin/sh
# Re-initialise the internal panel after the UEFI Shelf hands off to the
# Osilvfe 7.4 kernel. The panel driver inherits the bootloader's timing/DSC
# state and leaves the picture black until the panel is power-cycled.
export DISPLAY=${DISPLAY:-:0}
if [ -z "${XAUTHORITY:-}" ] && [ -f "$HOME/.Xauthority" ]; then
  export XAUTHORITY="$HOME/.Xauthority"
fi
sleep 5
if command -v xrandr >/dev/null 2>&1; then
  xrandr --output DSI-1 --mode 3000x2120 --rate 60 2>/dev/null || true
  sleep 1
fi
if command -v xset >/dev/null 2>&1; then
  xset dpms force off 2>/dev/null || true
  sleep 1
  xset dpms force on 2>/dev/null || true
fi
exit 0
