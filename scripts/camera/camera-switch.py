#!/usr/bin/python3
import os
os.environ.setdefault("GST_PLUGIN_PATH", "/opt/caihong-camera-test/camera/lib/gstreamer-1.0")
os.environ.setdefault("LD_LIBRARY_PATH", "/opt/caihong-camera-test/camera/lib")

import gi
gi.require_version("Gtk", "3.0")
gi.require_version("Gst", "1.0")
from gi.repository import Gtk, Gdk, GLib, Gst

Gst.init(None)

CAMERAS = [
    ("front", "Фронтальная (SC820CS 8 МП)", "/base/soc@0/cci@ac15000/i2c-bus@0/camera@10", "rotate-180"),
    ("rear", "Задняя (SC1320CS 13 МП)", "/base/soc@0/cci@ac15000/i2c-bus@1/camera@36", "rotate-180"),
]


class CameraWindow(Gtk.Window):
    def __init__(self):
        super().__init__(title="Камера OnePlus Pad 2")
        self.set_default_size(1280, 900)
        self.set_position(Gtk.WindowPosition.CENTER)
        self.idx = 0
        self.pipeline = None
        self.bus = None
        self._switching = False

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.add(box)

        self.video_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.video_box.set_size_request(1200, 760)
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

        self.btn = Gtk.Button(label="Переключить камеру")
        self.btn.set_size_request(280, 64)
        self.btn.connect("clicked", self.on_toggle)
        controls.pack_end(self.btn, False, False, 0)

        self.connect("destroy", self.on_destroy)
        self.show_all()
        GLib.idle_add(self.start_current)

    def _camera_text(self):
        return "Камера: " + CAMERAS[self.idx][1]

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
        key, name, path, flip_method = CAMERAS[self.idx]
        pipeline = Gst.Pipeline.new("camera")
        src = Gst.ElementFactory.make("libcamerasrc", "src")
        src.set_property("camera-name", path)
        q1 = Gst.ElementFactory.make("queue", "q1")
        conv = Gst.ElementFactory.make("videoconvert", "convert")
        flip = Gst.ElementFactory.make("videoflip", "flip")
        flip.set_property("method", flip_method)
        q2 = Gst.ElementFactory.make("queue", "q2")
        sink = Gst.ElementFactory.make("gtksink", "sink")
        if not all((pipeline, src, q1, conv, flip, q2, sink)):
            self.label.set_text("Ошибка: не найдены GStreamer-элементы")
            return False
        for e in (src, q1, conv, flip, q2, sink):
            pipeline.add(e)
        for a, b in ((src, q1), (q1, conv), (conv, flip), (flip, q2), (q2, sink)):
            if not a.link(b):
                self.label.set_text("Ошибка соединения GStreamer pipeline")
                return False
        widget = sink.get_property("widget")
        if widget is None:
            self.label.set_text("Ошибка: gtksink не создал окно")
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

    def on_toggle(self, *_):
        if self._switching:
            return
        self._switching = True
        self.btn.set_sensitive(False)
        self.idx = (self.idx + 1) % len(CAMERAS)
        self._stop_pipeline()
        self.label.set_text("Переключение...")
        GLib.timeout_add(900, self._restart_after_switch)

    def _restart_after_switch(self):
        self.start_current()
        self.btn.set_sensitive(True)
        self._switching = False
        return False

    def on_destroy(self, *_):
        self._stop_pipeline()
        Gtk.main_quit()


if __name__ == "__main__":
    win = CameraWindow()
    Gtk.main()
