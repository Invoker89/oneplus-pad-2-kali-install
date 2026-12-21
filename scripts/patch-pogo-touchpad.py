#!/usr/bin/env python3
"""Accept the KA026_A_1.5.2 touchpad report layout in oneplus-pogo-kbd.

The in-tree driver expects the newer KA026_A_1.5.7 payload:

    contacts[5 * n] | n | buttons            (5 * n + 2 bytes)

Keyboards still shipping KA026_A_1.5.2 prepend a length byte and one extra
pad byte before the contact count:

    length | contacts[5 * n] | pad | n | buttons   (5 * n + 4 bytes)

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
"""

NEW = """\tn = p[len - 2];
\tif (n > POGO_TP_FINGERS) {
\t\tdev_dbg(pk->dev, "bad touchpad report, len %u\\n", len);
\t\treturn;
\t}
\tbuttons = p[len - 1];

\t/*
\t * KA026_A_1.5.7 sends contacts directly (5n + 2).  Older
\t * KA026_A_1.5.2 firmware prefixes a length byte and keeps one pad
\t * byte before the count/buttons trailer (5n + 4).
\t */
\tif (len == 5 * n + 2) {
\t\tcontacts = p;
\t} else if (len == 5 * n + 4) {
\t\tcontacts = p + 1;
\t} else {
\t\tdev_dbg(pk->dev, "bad touchpad report, len %u\\n", len);
\t\treturn;
\t}

\tfor (i = 0; i < n; i++) {
\t\tconst u8 *c = contacts + 5 * i;
"""

OLD_DECL = """\tunsigned int n, i;
\tu8 buttons;
"""
NEW_DECL = """\tunsigned int n, i;
\tconst u8 *contacts;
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
