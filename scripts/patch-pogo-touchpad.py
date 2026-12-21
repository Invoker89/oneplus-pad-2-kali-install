#!/usr/bin/env python3
"""Accept the KA026_A_1.5.2 touchpad report layout in oneplus-pogo-kbd.

The in-tree driver expects the newer KA026_A_1.5.7 payload:

    5-byte contacts[5 * n] | n | buttons            (5 * n + 2 bytes)

Keyboards still shipping KA026_A_1.5.2 insert two extra bytes (a little-endian
scan timestamp) between the contacts and the count/buttons trailer:

    5-byte contacts[5 * n] | scan_time[2] | n | buttons   (5 * n + 4 bytes)

Contact layout and little-endian coordinates are identical in both formats.
The stock Android driver accepts both layouts; without this, Linux rejects
every touchpad frame with "bad touchpad report, len 9/14/19".

Right-click on this laptop-style touchpad is provided by the synaptics Xorg
driver (bottom-right corner tap); no driver BUTTONPAD changes are needed.

usage: patch-pogo-touchpad.py /path/to/pad2-linux
"""
import pathlib
import sys

OLD = """\tn = p[len - 2];
\tif (n > POGO_TP_FINGERS || len != 5 * n + 2) {
\t\tdev_dbg(pk->dev, "bad touchpad report, len %u\\n", len);
\t\treturn;
\t}
\tbuttons = p[len - 1];
"""

NEW = """\tn = p[len - 2];
\t/*
\t * KA026_A_1.5.7 sends 5n + 2 bytes; older KA026_A_1.5.2 firmware
\t * inserts a 2-byte scan timestamp before count/buttons (5n + 4).
\t * Contacts and little-endian coordinates are otherwise identical.
\t */
\tif (n > POGO_TP_FINGERS || (len != 5 * n + 2 && len != 5 * n + 4)) {
\t\tdev_dbg(pk->dev, "bad touchpad report, len %u\\n", len);
\t\treturn;
\t}
\tbuttons = p[len - 1];
"""


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    path = pathlib.Path(sys.argv[1]) / "drivers/input/misc/oneplus-pogo-kbd.c"
    text = path.read_text()
    if NEW in text:
        print("patch-pogo-touchpad: already patched, nothing to do")
        return
    if text.count(OLD) != 1:
        sys.exit("patch-pogo-touchpad: expected source block not found exactly once")
    path.write_text(text.replace(OLD, NEW, 1))
    print("patch-pogo-touchpad: enabled KA026_A_1.5.2 touchpad report layout")


if __name__ == "__main__":
    main()
