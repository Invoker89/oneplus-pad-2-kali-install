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

When tp_right_button=1 is requested, also stop advertising INPUT_PROP_BUTTONPAD:
libinput rejects clickpads that advertise BTN_RIGHT ("kernel bug: clickpad
advertising right button") and drops the firmware's right-click.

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

OLD_BUTTONPAD = "\t__set_bit(INPUT_PROP_BUTTONPAD, input->propbit);\n"
NEW_BUTTONPAD = """\t/* Firmware right-clicks are only real BTN_RIGHT when tp_right_button=1;
\t * libinput treats a clickpad with BTN_RIGHT as a kernel bug. */
\tif (!tp_right_button)
\t\t__set_bit(INPUT_PROP_BUTTONPAD, input->propbit);
"""


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    path = pathlib.Path(sys.argv[1]) / "drivers/input/misc/oneplus-pogo-kbd.c"
    text = path.read_text()
    changed = False
    if NEW not in text:
        if text.count(OLD) != 1:
            sys.exit("patch-pogo-touchpad: expected report block not found exactly once")
        text = text.replace(OLD, NEW, 1)
        changed = True
    if NEW_BUTTONPAD not in text:
        if text.count(OLD_BUTTONPAD) != 1:
            sys.exit("patch-pogo-touchpad: expected BUTTONPAD line not found exactly once")
        text = text.replace(OLD_BUTTONPAD, NEW_BUTTONPAD, 1)
        changed = True
    if changed:
        path.write_text(text)
        print("patch-pogo-touchpad: enabled KA026_A_1.5.2 layout + right-button mode")
    else:
        print("patch-pogo-touchpad: already patched, nothing to do")


if __name__ == "__main__":
    main()
