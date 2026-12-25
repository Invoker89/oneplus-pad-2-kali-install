#!/usr/bin/env python3
"""LightDM display-setup-script: paint Kali boot splash on X root and spawn watcher.

Runs synchronously in ~0.1-0.2s (non-blocking, alarm-guarded) and exits 0 so X / session
startup is never delayed or failed. If the pre-baked root splash buffer is absent, exits 0.
"""
import ctypes as C
import os
import signal
import subprocess
import sys
import time

RAW = "/usr/share/caihong/root-splash-3000x2120.bgrx"
WATCH = "/usr/local/sbin/caihong-x-watch.py"
LOG = "/tmp/x-boot-splash.log"


def log(msg):
    try:
        with open(LOG, "a") as f:
            f.write(f"{time.monotonic():.3f} {msg}\n")
            f.flush()
    except Exception:
        pass


def do_paint():
    if not os.path.isfile(RAW):
        return 0
    x11 = C.cdll.LoadLibrary("libX11.so.6")
    x11.XOpenDisplay.restype = C.c_void_p
    x11.XOpenDisplay.argtypes = [C.c_char_p]
    x11.XDefaultRootWindow.restype = C.c_ulong
    x11.XDefaultRootWindow.argtypes = [C.c_void_p]
    x11.XDefaultScreen.restype = C.c_int
    x11.XDefaultScreen.argtypes = [C.c_void_p]
    x11.XDisplayWidth.restype = C.c_int
    x11.XDisplayWidth.argtypes = [C.c_void_p, C.c_int]
    x11.XDisplayHeight.restype = C.c_int
    x11.XDisplayHeight.argtypes = [C.c_void_p, C.c_int]
    x11.XDefaultVisual.restype = C.c_void_p
    x11.XDefaultVisual.argtypes = [C.c_void_p, C.c_int]
    x11.XDefaultDepth.restype = C.c_int
    x11.XDefaultDepth.argtypes = [C.c_void_p, C.c_int]
    x11.XCreatePixmap.restype = C.c_ulong
    x11.XCreatePixmap.argtypes = [C.c_void_p, C.c_ulong, C.c_uint, C.c_uint, C.c_uint]
    x11.XCreateGC.restype = C.c_void_p
    x11.XCreateGC.argtypes = [C.c_void_p, C.c_ulong, C.c_ulong, C.c_void_p]
    x11.XCreateImage.restype = C.c_void_p
    x11.XCreateImage.argtypes = [C.c_void_p, C.c_void_p, C.c_uint, C.c_int, C.c_int, C.c_void_p, C.c_uint, C.c_uint, C.c_int, C.c_int]
    x11.XPutImage.argtypes = [C.c_void_p, C.c_ulong, C.c_void_p, C.c_void_p, C.c_int, C.c_int, C.c_int, C.c_int, C.c_uint, C.c_uint]
    x11.XSetWindowBackgroundPixmap.argtypes = [C.c_void_p, C.c_ulong, C.c_ulong]
    x11.XClearWindow.argtypes = [C.c_void_p, C.c_ulong]
    x11.XFlush.argtypes = [C.c_void_p]
    x11.XFreeGC.argtypes = [C.c_void_p, C.c_void_p]

    dpy = x11.XOpenDisplay(None)
    if not dpy:
        log("open display failed")
        return 1
    root = x11.XDefaultRootWindow(dpy)
    scr = x11.XDefaultScreen(dpy)
    w = x11.XDisplayWidth(dpy, scr)
    h = x11.XDisplayHeight(dpy, scr)
    vis = x11.XDefaultVisual(dpy, scr)
    depth = x11.XDefaultDepth(dpy, scr)

    data = open(RAW, "rb").read(w * h * 4)
    if len(data) < w * h * 4:
        log("short root splash buffer")
        return 1
    buf = C.create_string_buffer(len(data))
    C.memmove(buf, data, len(data))

    pixmap = x11.XCreatePixmap(dpy, root, w, h, depth)
    gc = x11.XCreateGC(dpy, pixmap, 0, None)
    ximage = x11.XCreateImage(dpy, vis, depth, 2, 0, C.cast(buf, C.c_void_p), w, h, 32, w * 4)
    if not (pixmap and gc and ximage):
        return 2
    x11.XPutImage(dpy, pixmap, gc, ximage, 0, 0, 0, 0, w, h)
    x11.XFlush(dpy)
    x11.XSetWindowBackgroundPixmap(dpy, root, pixmap)
    x11.XClearWindow(dpy, root)
    x11.XFlush(dpy)
    x11.XFreeGC(dpy, gc)
    x11.XFlush(dpy)
    log("root bg painted")
    return 0


def on_alarm(*_args):
    os._exit(0)


def main():
    signal.signal(signal.SIGALRM, on_alarm)
    signal.alarm(4)
    try:
        do_paint()
    except Exception as e:
        log(f"paint error: {e}")
    if os.path.isfile(WATCH) and os.path.isfile(RAW):
        try:
            subprocess.Popen(
                ["/usr/bin/python3", WATCH, "--duration", "14"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
                close_fds=True,
            )
            log("watch spawned")
        except Exception as e:
            log(f"watch spawn failed: {e}")
    os._exit(0)


if __name__ == "__main__":
    main()
