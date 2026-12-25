#!/usr/bin/python3
import fcntl
import os
import subprocess
import sys
os.environ.setdefault("GST_PLUGIN_PATH", "/opt/caihong-camera-test/camera/lib/gstreamer-1.0")
os.environ.setdefault("LD_LIBRARY_PATH", "/opt/caihong-camera-test/camera/lib")

import gi
gi.require_version("Gtk", "3.0")
gi.require_version("Gst", "1.0")
from gi.repository import Gtk, GLib, Gst

Gst.init(None)

CAMERAS = [
    ("front", "Фронтальная (SC820CS)", "/base/soc@0/cci@ac15000/i2c-bus@0/camera@10", 1632, 1224),
    ("rear", "Задняя (SC1320CS)", "/base/soc@0/cci@ac15000/i2c-bus@1/camera@36", 2104, 1560),
]
FLIPS = [("rotate-180", "180°"), ("none", "0°"), ("rotate-90", "90°"), ("rotate-270", "270°")]


class CameraWindow(Gtk.Window):
    def __init__(self):
        super().__init__(title="Камера OnePlus Pad 2")
        self.set_default_size(1280, 860)
        self.set_position(Gtk.WindowPosition.CENTER)
        self.idx = 0
        self.flip_idx = 0
        self.pipeline = None
        self.bus = None
        self._switching = False

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.add(box)

        self.video_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.video_box.set_size_request(1200, 720)
        box.pack_start(self.video_box, True, True, 0)

        controls = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        controls.set_margin_start(12)
        controls.set_margin_end(12)
        controls.set_margin_top(6)
        controls.set_margin_bottom(12)
        box.pack_start(controls, False, False, 0)

        self.label = Gtk.Label(label=self._camera_text())
        self.label.set_xalign(0)
        controls.pack_start(self.label, True, True, 0)

        self.flip_btn = Gtk.Button(label=self._flip_label())
        self.flip_btn.set_size_request(160, 56)
        self.flip_btn.connect("clicked", self.on_flip_cycle)
        controls.pack_end(self.flip_btn, False, False, 0)

        self.btn = Gtk.Button(label="Переключить камеру")
        self.btn.set_size_request(260, 56)
        self.btn.connect("clicked", self.on_toggle)
        controls.pack_end(self.btn, False, False, 0)

        self.connect("destroy", self.on_destroy)
        self.show_all()
        GLib.idle_add(self.start_current)

    def _camera_text(self):
        _, name, _, w, h = CAMERAS[self.idx]
        return f"Камера: {name} ({w}×{h})"

    def _flip_label(self):
        return "Поворот: " + FLIPS[self.flip_idx][1]

    def _stop_pipeline(self):
        if self.bus is not None:
            self.bus.remove_signal_watch()
            self.bus = None
        if self.pipeline is not None:
            self.pipeline.set_state(Gst.State.NULL)
            self.pipeline = None
        for ch in self.video_box.get_children():
            self.video_box.remove(ch)

    def start_current(self):
        self._stop_pipeline()
        key, name, path, w, h = CAMERAS[self.idx]
        flip_method = FLIPS[self.flip_idx][0]
        pipeline = Gst.Pipeline.new("camera")
        src = Gst.ElementFactory.make("libcamerasrc", "src")
        src.set_property("camera-name", path)
        caps = Gst.Caps.from_string(f"video/x-raw,width={w},height={h}")
        cf = Gst.ElementFactory.make("capsfilter", "caps")
        cf.set_property("caps", caps)
        q1 = Gst.ElementFactory.make("queue", "q1")
        conv = Gst.ElementFactory.make("videoconvert", "convert")
        flip = Gst.ElementFactory.make("videoflip", "flip")
        flip.set_property("method", flip_method)
        q2 = Gst.ElementFactory.make("queue", "q2")
        sink = Gst.ElementFactory.make("gtksink", "sink")
        elems = (src, cf, q1, conv, flip, q2, sink)
        if not all(elems) or not pipeline:
            self.label.set_text("Ошибка: не найдены GStreamer-элементы")
            return False
        for e in elems:
            pipeline.add(e)
        for a, b in zip(elems[:-1], elems[1:]):
            if not a.link(b):
                self.label.set_text("Ошибка соединения GStreamer pipeline")
                pipeline.set_state(Gst.State.NULL)
                return False
        widget = sink.get_property("widget")
        if widget is None:
            self.label.set_text("Ошибка: gtksink не создал окно")
            pipeline.set_state(Gst.State.NULL)
            return False
        self.video_box.pack_start(widget, True, True, 0)
        widget.show_all()
        bus = pipeline.get_bus()
        bus.add_signal_watch()
        bus.connect("message", self.on_bus_message)
        ret = pipeline.set_state(Gst.State.PLAYING)
        if ret == Gst.StateChangeReturn.FAILURE:
            self.label.set_text("Ошибка запуска камеры")
            pipeline.set_state(Gst.State.NULL)
            return False
        self.pipeline = pipeline
        self.bus = bus
        self.label.set_text(self._camera_text())
        return False

    def on_bus_message(self, bus, msg):
        if msg.type == Gst.MessageType.ERROR:
            err, dbg = msg.parse_error()
            print("GST ERROR:", err.message, dbg, flush=True)
            self.label.set_text("Ошибка камеры: " + err.message)
        return True

    def _schedule_restart(self):
        self._switching = True
        self.btn.set_sensitive(False)
        self.flip_btn.set_sensitive(False)
        self._stop_pipeline()
        GLib.timeout_add(800, self._restart_after_switch)

    def _restart_after_switch(self):
        self.start_current()
        self.btn.set_sensitive(True)
        self.flip_btn.set_sensitive(True)
        self._switching = False
        return False

    def on_toggle(self, *_):
        if self._switching:
            return
        self.idx = (self.idx + 1) % len(CAMERAS)
        self.label.set_text("Переключение...")
        self._schedule_restart()

    def on_flip_cycle(self, *_):
        if self._switching:
            return
        self.flip_idx = (self.flip_idx + 1) % len(FLIPS)
        self.flip_btn.set_label(self._flip_label())
        self._schedule_restart()

    def on_destroy(self, *_):
        self._stop_pipeline()
        Gtk.main_quit()


def acquire_single_instance_lock(lock_path="/tmp/caihong-camera-switch.lock"):
    """Non-blocking advisory lock so two windows never compete for the same sensor.
    Returns an open fd (kept alive by caller for process lifetime) or None if already locked.
    """
    fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o666)
    try:
        os.chmod(lock_path, 0o666)
    except OSError:
        pass
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        os.close(fd)
        return None
    return fd


def _focus_existing_window():
    for cmd in (
        ["wmctrl", "-a", "Камера OnePlus Pad 2"],
        ["xdotool", "search", "--name", "Камера OnePlus Pad 2", "windowactivate"],
    ):
        try:
            r = subprocess.run(cmd, timeout=2, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            if r.returncode == 0:
                return True
        except Exception:
            continue
    return False


if __name__ == "__main__":
    _lock_fd = acquire_single_instance_lock()
    if _lock_fd is None:
        _focus_existing_window()
        sys.exit(0)
    win = CameraWindow()
    Gtk.main()
