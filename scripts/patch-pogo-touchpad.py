#!/usr/bin/env python3
"""Accept the KA026_A_1.5.2 touchpad report layout in oneplus-pogo-kbd.

The in-tree driver expects the newer KA026_A_1.5.7 payload:

    contacts[5 * n] | n | buttons            (5 * n + 2 bytes, LE coordinates)

Keyboards still shipping KA026_A_1.5.2 prepend a length byte, keep one pad
byte before the contact count and send big-endian coordinates:

    length | contacts[5 * n] | pad | n | buttons   (5 * n + 4 bytes, BE coordinates)

The stock Android driver accepts both layouts; without this, Linux rejects
every touchpad frame with "bad touchpad report, len 9/14/19".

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

\tfor (i = 0; i < n; i++) {
\t\tconst u8 *c = p + 5 * i;
\t\tunsigned int id = c[0] >> 4;
\t\tbool tip = c[0] & BIT(1);

\t\tif (id >= POGO_TP_FINGERS)
\t\t\tcontinue;
\t\tinput_mt_slot(input, id);
\t\tinput_mt_report_slot_state(input, MT_TOOL_FINGER, tip);
\t\tif (tip) {
\t\t\tinput_report_abs(input, ABS_MT_POSITION_X, get_unaligned_le16(c + 1));
\t\t\tinput_report_abs(input, ABS_MT_POSITION_Y, get_unaligned_le16(c + 3));
\t\t}
\t}
"""

NEW = """\tn = p[len - 2];
\tif (n > POGO_TP_FINGERS) {
\t\tdev_dbg(pk->dev, "bad touchpad report, len %u\\n", len);
\t\treturn;
\t}
\tbuttons = p[len - 1];

\t/*
\t * KA026_A_1.5.7 sends little-endian coordinates directly (5n + 2).
\t * Older KA026_A_1.5.2 prefixes a length byte, keeps one pad byte
\t * before the count/buttons trailer and sends big-endian coordinates
\t * (5n + 4).
\t */
\tif (len == 5 * n + 2) {
\t\tcontacts = p;
\t} else if (len == 5 * n + 4) {
\t\tdev_dbg(pk->dev, "tp raw len=%u: %*ph\\n", len, len, p);
\t\tcontacts = p + 1;
\t\tbig_endian = true;
\t} else {
\t\tdev_dbg(pk->dev, "bad touchpad report, len %u\\n", len);
\t\treturn;
\t}

\tfor (i = 0; i < n; i++) {
\t\tconst u8 *c = contacts + 5 * i;
\t\tunsigned int id = c[0] >> 4;
\t\tbool tip = c[0] & BIT(1);

\t\tif (id >= POGO_TP_FINGERS)
\t\t\tcontinue;
\t\tinput_mt_slot(input, id);
\t\tinput_mt_report_slot_state(input, MT_TOOL_FINGER, tip);
\t\tif (tip) {
\t\t\tif (big_endian) {
\t\t\t\tinput_report_abs(input, ABS_MT_POSITION_X, get_unaligned_be16(c + 1));
\t\t\t\tinput_report_abs(input, ABS_MT_POSITION_Y, get_unaligned_be16(c + 3));
\t\t\t} else {
\t\t\t\tinput_report_abs(input, ABS_MT_POSITION_X, get_unaligned_le16(c + 1));
\t\t\t\tinput_report_abs(input, ABS_MT_POSITION_Y, get_unaligned_le16(c + 3));
\t\t\t}
\t\t}
\t}
"""

OLD_DECL = """\tunsigned int n, i;
\tu8 buttons;
"""
NEW_DECL = """\tunsigned int n, i;
\tconst u8 *contacts;
\tbool big_endian = false;
\tu8 buttons;
"""


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    path = pathlib.Path(sys.argv[1]) / "drivers/input/misc/oneplus-pogo-kbd.c"
    text = path.read_text()
    if NEW in text:
        print("patch-pogo-touchpad: already patched, nothing to do")
        return
    if text.count(OLD) != 1 or text.count(OLD_DECL) != 1:
        sys.exit("patch-pogo-touchpad: expected source block not found exactly once")
    text = text.replace(OLD_DECL, NEW_DECL, 1).replace(OLD, NEW, 1)
    path.write_text(text)
    print("patch-pogo-touchpad: enabled KA026_A_1.5.2 touchpad report layout")


if __name__ == "__main__":
    main()
