#!/usr/bin/env python3
"""Add Pad 2 Miracast quality overrides to gnome-network-displays 0.99.0.

By default upstream picks 1920x1080@30 and caps the H.264 bitrate at
4096 kbit/s. For debugging TVs/dongles we allow overriding both with
environment variables (the launcher /usr/local/bin/pad2-miracast sets the same
defaults explicitly):

    PAD2_WFD_RES=1920x1080@30
    PAD2_WFD_BITRATE=4096

Run on a disposable source tree:
    python3 scripts/patch-gnome-network-displays.py /path/to/gnome-network-displays-0.99.0
"""
from __future__ import annotations

import sys
from pathlib import Path


def replace_once(text: str, old: str, new: str, what: str) -> str:
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"{what}: expected exactly one match, got {count}")
    return text.replace(old, new, 1)


CLIENT_INCLUDE_OLD = "#include <glib-object.h>\n"
CLIENT_INCLUDE_NEW = "#include <glib-object.h>\n#include <stdio.h>\n"

CLIENT_OLD = """  self->params->selected_resolution->refresh_rate = 30;
  self->params->selected_resolution->interlaced = FALSE;
#if 0
}
}
#endif
  g_debug ("selected resolution %i, %i @%i", self->params->selected_resolution->width, self->params->selected_resolution->height, self->params->selected_resolution->refresh_rate);
"""

CLIENT_NEW = """  self->params->selected_resolution->refresh_rate = 30;
  self->params->selected_resolution->interlaced = FALSE;
#if 0
}
}
#endif
  /* Pad 2: allow overriding the selected Miracast resolution/refresh rate. */
  {
    const gchar *pad2_res = g_getenv ("PAD2_WFD_RES");
    if (pad2_res != NULL && pad2_res[0] != '\\0')
      {
        guint pad2_w = 0, pad2_h = 0, pad2_fps = 0;

        if (sscanf (pad2_res, "%ux%u@%u", &pad2_w, &pad2_h, &pad2_fps) == 3 &&
            pad2_w > 0 && pad2_h > 0 && pad2_fps > 0 && pad2_fps <= 120)
          {
            self->params->selected_resolution->width = pad2_w;
            self->params->selected_resolution->height = pad2_h;
            self->params->selected_resolution->refresh_rate = pad2_fps;
          }
        else
          g_warning ("Ignoring invalid PAD2_WFD_RES=%s (expected WxH@FPS)", pad2_res);
      }
  }
  g_debug ("selected resolution %i, %i @%i", self->params->selected_resolution->width, self->params->selected_resolution->height, self->params->selected_resolution->refresh_rate);
"""

FACTORY_OLD = """  /* Limit initial video bitrate to 512kBit/s to ensure we don't
   * saturate the wifi link.
   * This is a rather bad method, but it kind of works. */
  bitrate_kbit = MIN (bitrate_kbit, 512 * 8);

  if (resolution->interlaced)
"""

FACTORY_NEW = """  /* Limit initial video bitrate to 512kBit/s to ensure we don't
   * saturate the wifi link.
   * This is a rather bad method, but it kind of works. */
  bitrate_kbit = MIN (bitrate_kbit, 512 * 8);

  /* Pad 2: allow overriding the WFD video bitrate (kbit/s). */
  {
    const gchar *pad2_bitrate = g_getenv ("PAD2_WFD_BITRATE");
    if (pad2_bitrate != NULL && pad2_bitrate[0] != '\\0')
      {
        gint64 pad2_value = g_ascii_strtoll (pad2_bitrate, NULL, 10);

        if (pad2_value > 0 && pad2_value <= 1000000)
          bitrate_kbit = (guint) pad2_value;
        else
          g_warning ("Ignoring invalid PAD2_WFD_BITRATE=%s (expected kbit/s)", pad2_bitrate);
      }
  }

  if (resolution->interlaced)
"""


def main() -> int:
    if len(sys.argv) != 2:
        raise SystemExit("usage: patch-gnome-network-displays.py /path/to/gnome-network-displays-0.99.0")
    root = Path(sys.argv[1]).resolve()
    client = root / "src" / "wfd" / "wfd-client.c"
    factory = root / "src" / "wfd" / "wfd-media-factory.c"
    for p in (client, factory):
        if not p.is_file():
            raise SystemExit(f"missing {p}")

    text = client.read_text()
    text = replace_once(text, CLIENT_INCLUDE_OLD, CLIENT_INCLUDE_NEW, str(client))
    text = replace_once(text, CLIENT_OLD, CLIENT_NEW, str(client))
    client.write_text(text, newline="\n")

    text = factory.read_text()
    text = replace_once(text, FACTORY_OLD, FACTORY_NEW, str(factory))
    factory.write_text(text, newline="\n")

    print("gnome-network-displays: PAD2_WFD_RES / PAD2_WFD_BITRATE overrides added")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
