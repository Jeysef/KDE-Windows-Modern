"""Live-session helpers: screenshots, KWin D-Bus calls, the log.

On the hidden desktop of hidden.sh ($WM_HIDDEN is set), screenshots come
straight from KWin and the log is the session's own file.
"""

import json
import os
import pathlib
import subprocess
import threading
import time

HIDDEN = os.environ.get("WM_HIDDEN")


def _spectacle_last_save(value=None):
    """Read, or with value write back, Spectacle's remembered save location."""
    args = ["--file", "spectaclerc", "--group", "ImageSave", "--key", "lastImageSaveLocation"]
    if value is None:
        return subprocess.run(["kreadconfig6", *args], capture_output=True, text=True).stdout.strip()
    if value:
        subprocess.run(["kwriteconfig6", *args, value], check=False)
    else:
        subprocess.run(["kwriteconfig6", *args, "--delete"], check=False)
    return value


def _capture_hidden(path):
    """The whole screen from KWin's ScreenShot2, as raw pixels through a pipe."""
    import gi
    gi.require_version("Gio", "2.0")
    from gi.repository import Gio, GLib
    from PIL import Image
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    read, write = os.pipe()
    chunks = []
    reader = threading.Thread(target=lambda: chunks.append(os.fdopen(read, "rb").read()))
    reader.start()
    try:
        fds = Gio.UnixFDList.new()
        fds.append(write)
        options = {"include-cursor": GLib.Variant("b", True)}
        reply, _ = bus.call_with_unix_fd_list_sync(
            "org.kde.KWin", "/org/kde/KWin/ScreenShot2", "org.kde.KWin.ScreenShot2", "CaptureWorkspace",
            GLib.Variant("(a{sv}h)", (options, 0)), None, Gio.DBusCallFlags.NONE, 10000, fds, None)
    finally:
        os.close(write)
        fds = None                      # its own copy, or the reader never sees the end
    reader.join(10)
    info = reply.unpack()[0]
    size = (info["width"], info["height"])
    # QImage::Format: 4–6 are (A)RGB32, blue first in memory; 16–18 are RGBA8888.
    order = {4: "BGRX", 5: "BGRX", 6: "BGRX", 16: "RGBX", 17: "RGBX", 18: "RGBX"}[info["format"]]
    Image.frombytes("RGB", size, chunks[0], "raw", order, info["stride"]).save(path, compress_level=1)


def screenshot(path):
    pathlib.Path(path).parent.mkdir(parents=True, exist_ok=True)
    if HIDDEN:
        return _capture_hidden(path)
    # Spectacle remembers every --output path as the user's last save
    # location ("Save As" then opens in our temp folder). Put it back.
    saved = _spectacle_last_save()
    try:
        subprocess.run(["spectacle", "--background", "--nonotify", "--fullscreen", "--output", str(path)],
                       timeout=30, check=True)
        # spectacle can return before it has saved (it may hand the capture
        # to a running instance) and writes its config after the file.
        end = time.time() + 10
        while time.time() < end and not pathlib.Path(path).exists():
            time.sleep(0.1)
        time.sleep(0.5)
    finally:
        _spectacle_last_save(saved)


def kwin_call(path, method, *args):
    return subprocess.run(["dbus-send", "--session", "--print-reply", "--type=method_call",
                           "--dest=org.kde.KWin", path, method, *args],
                          capture_output=True, text=True).stdout


def kwin_property(name):
    reply = kwin_call("/KWin", "org.freedesktop.DBus.Properties.Get", "string:org.kde.KWin", f"string:{name}")
    return reply.split()[-1] if reply else None


def kwin_reconfigure():
    kwin_call("/KWin", "org.kde.KWin.reconfigure")


def now():
    return time.strftime("%Y-%m-%d %H:%M:%S")


def journal(since, comm=None):
    if HIDDEN:      # "date time program: message" (hidden.sh sets the pattern)
        lines = (pathlib.Path(HIDDEN) / "log.txt").read_text(errors="replace").splitlines()
        dated = [line for line in lines if line[:2] == "20" and line[19:20] == " " and line[:19] >= since]
        return [line[20:].split(": ", 1)[-1] for line in dated
                if not comm or line[20:].startswith(comm + ": ")]
    args = ["journalctl", "--user", "-b", "--since", since, "--no-pager", "-o", "cat"]
    if comm:
        args.append(f"_COMM={comm}")
    return subprocess.run(args, capture_output=True, text=True).stdout.splitlines()


def qml_warnings(since, comm="plasmashell", ignore=()):
    """QML warnings (lines carrying a qrc:/ or file:/ location) since a time."""
    return [line for line in journal(since, comm)
            if ("qrc:/" in line or "file:/" in line) and not any(i in line for i in ignore)]


class Checks:
    """Collects PASS/FAIL lines; a scenario fails if any check fails."""

    def __init__(self):
        self.failures = []

    def check(self, ok, message):
        print(("  PASS  " if ok else "  FAIL  ") + message)
        if not ok:
            self.failures.append(message)
        return ok


def dump(obj):
    return json.dumps(obj, ensure_ascii=False)
