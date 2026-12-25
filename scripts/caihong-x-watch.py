#!/usr/bin/env python3
"""Passive X splash keeper for the xfdesktop handoff.
- Keeps root window background pixmap set to the Kali splash.
- Listens for CreateNotify / MapNotify on root and sets fullscreen depth-24 windows'
  background pixmap to the same splash pixmap, so xfdesktop's window background
  shows the splash instead of solid black while xfdesktop loads the wallpaper.
- Ignores X protocol errors (BadWindow/BadMatch) instead of exiting.
Exits cleanly after --duration seconds. X server refcounts the pixmap, so it
stays alive on windows referencing it after we exit.
"""
import ctypes as C
import os
import select
import struct
import sys
import time

RAW = '/usr/share/caihong/root-splash-3000x2120.bgrx'
SubstructureNotifyMask = (1 << 19)
# Native LP64 Xlib XCreateWindowEvent / XMapEvent: int type@0, ..., Window window@40
EV_WINDOW_OFF = 40

ERR_HANDLER = C.CFUNCTYPE(C.c_int, C.c_void_p, C.c_void_p)


def log(msg):
    try:
        with open('/tmp/x-boot-splash.log', 'a') as f:
            f.write(f'{time.monotonic():.3f} watch: {msg}\n')
            f.flush()
    except Exception:
        pass


def main():
    duration = 14.0
    if '--duration' in sys.argv:
        duration = float(sys.argv[sys.argv.index('--duration') + 1])
    x11 = C.cdll.LoadLibrary('libX11.so.6')
    x11.XOpenDisplay.restype = C.c_void_p
    x11.XOpenDisplay.argtypes = [C.c_char_p]
    x11.XSetErrorHandler.restype = C.c_void_p
    x11.XSetErrorHandler.argtypes = [ERR_HANDLER]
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
    x11.XSelectInput.argtypes = [C.c_void_p, C.c_ulong, C.c_long]
    x11.XFlush.argtypes = [C.c_void_p]
    x11.XSync.argtypes = [C.c_void_p, C.c_int]
    x11.XPending.argtypes = [C.c_void_p]
    x11.XNextEvent.argtypes = [C.c_void_p, C.c_void_p]
    x11.XConnectionNumber.restype = C.c_int
    x11.XConnectionNumber.argtypes = [C.c_void_p]
    x11.XGetGeometry.restype = C.c_int
    x11.XGetGeometry.argtypes = [C.c_void_p, C.c_ulong, C.POINTER(C.c_ulong), C.POINTER(C.c_int), C.POINTER(C.c_int), C.POINTER(C.c_uint), C.POINTER(C.c_uint), C.POINTER(C.c_uint), C.POINTER(C.c_uint)]
    x11.XFreeGC.argtypes = [C.c_void_p, C.c_void_p]

    err_cb = ERR_HANDLER(lambda dpy, ev: 0)  # swallow protocol errors, never exit
    x11.XSetErrorHandler(err_cb)

    dpy = x11.XOpenDisplay(None)
    if not dpy:
        log('no display')
        return 0
    root = x11.XDefaultRootWindow(dpy)
    scr = x11.XDefaultScreen(dpy)
    w = x11.XDisplayWidth(dpy, scr)
    h = x11.XDisplayHeight(dpy, scr)
    vis = x11.XDefaultVisual(dpy, scr)
    depth = x11.XDefaultDepth(dpy, scr)

    data = open(RAW, 'rb').read(w * h * 4)
    buf = C.create_string_buffer(len(data))
    C.memmove(buf, data, len(data))
    pixmap = x11.XCreatePixmap(dpy, root, w, h, depth)
    gc = x11.XCreateGC(dpy, pixmap, 0, None)
    ximage = x11.XCreateImage(dpy, vis, depth, 2, 0, C.cast(buf, C.c_void_p), w, h, 32, w * 4)
    if pixmap and gc and ximage:
        x11.XPutImage(dpy, pixmap, gc, ximage, 0, 0, 0, 0, w, h)
        x11.XFlush(dpy)
        x11.XFreeGC(dpy, gc)
        x11.XSetWindowBackgroundPixmap(dpy, root, pixmap)
        x11.XClearWindow(dpy, root)
        x11.XFlush(dpy)
        log(f'root bg set ({w}x{h} depth {depth})')
    else:
        log(f'pixmap alloc failed p={pixmap} gc={gc} img={ximage}')
        return 0

    x11.XSelectInput(dpy, root, SubstructureNotifyMask)
    x11.XFlush(dpy)
    fd = x11.XConnectionNumber(dpy)
    evbuf = C.create_string_buffer(192)
    patched = set()
    t0 = time.monotonic()
    next_root_check = t0 + 1.0
    while time.monotonic() - t0 < duration:
        now = time.monotonic()
        if now >= next_root_check:
            next_root_check = now + 1.0
            x11.XSetWindowBackgroundPixmap(dpy, root, pixmap)
            x11.XFlush(dpy)
        r, _, _ = select.select([fd], [], [], 0.2)
        while x11.XPending(dpy) > 0:
            x11.XNextEvent(dpy, evbuf)
            etype = struct.unpack_from('<i', evbuf.raw, 0)[0]
            if etype not in (16, 18):  # CreateNotify, MapNotify
                continue
            wid = struct.unpack_from('<Q', evbuf.raw, EV_WINDOW_OFF)[0]
            if not wid or wid == root:
                continue
            rr = C.c_ulong()
            x = C.c_int(); y = C.c_int()
            ww = C.c_uint(); hh = C.c_uint(); bw = C.c_uint(); dp = C.c_uint()
            ok = x11.XGetGeometry(dpy, wid, C.byref(rr), C.byref(x), C.byref(y), C.byref(ww), C.byref(hh), C.byref(bw), C.byref(dp))
            x11.XSync(dpy, 0)
            if not ok:
                continue
            if dp.value == depth and ww.value >= int(w * 0.8) and hh.value >= int(h * 0.8):
                x11.XSetWindowBackgroundPixmap(dpy, wid, pixmap)
                x11.XClearWindow(dpy, wid)
                x11.XSync(dpy, 0)
                is_new = wid not in patched
                patched.add(wid)
                log(f'patched wid={hex(wid)} {ww.value}x{hh.value} type={etype} new={is_new} t={time.monotonic()-t0:.2f}s')
    x11.XFlush(dpy)
    log('exit cleanly')
    return 0


if __name__ == '__main__':
    sys.exit(main())
