#!/bin/bash
# Miracast launcher for OnePlus Pad 2 (caihong).
# Starts the patched gnome-network-displays from /opt/pad2-miracast with
# max-quality defaults for the TV dongle (1080p30, 4096 kbit/s).
set -e
export PAD2_WFD_RES="${PAD2_WFD_RES:-1920x1080@30}"
export PAD2_WFD_BITRATE="${PAD2_WFD_BITRATE:-4096}"
exec /opt/pad2-miracast/bin/gnome-network-displays "$@"
