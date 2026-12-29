"""The taskbar's task buttons, found through AT-SPI, and KWin's active window.

Panel positions from AT-SPI are screen coordinates (popups are not: their
positions are relative to the popup window).
"""
import pathlib
import subprocess
import tempfile
import time

from e2e import a11y
from e2e.session import HIDDEN, journal, now

NOT_TASKS = ("Search", "Task View")       # optional Windows Modern buttons next to Start


def task_buttons(include_buttons=False):
    """Buttons right of Start on the same panel row, up to the first gap (the tray).

    Other widgets on the panel (system monitors left of Start, the tray) are
    not tasks; the Search/Task View buttons are skipped unless asked for.
    """
    start = a11y.find("plasmashell", "Start", role="button", visible=False)
    if not start:
        raise RuntimeError("Start button not found")
    # Same row = same vertical centre: Start (42 px) and tasks (48 px) differ in height.
    row_mid, panel_win = start.rect[1] + start.rect[3] // 2, start.window
    nodes = sorted((n for n in a11y.nodes("plasmashell")
                    if n.showing and n.role == "button" and n.window == panel_win
                    and abs(n.rect[1] + n.rect[3] // 2 - row_mid) <= 2
                    and n.rect[2] > 0 and n.name and n.rect[0] >= start.rect[0] + start.rect[2]),
                   key=lambda n: n.rect[0])
    out, edge = [], start.rect[0] + start.rect[2]
    for n in nodes:
        if n.rect[0] - edge > 8:
            break
        out.append(n)
        edge = n.rect[0] + n.rect[2]
    return out if include_buttons else [n for n in out if n.name not in NOT_TASKS]


def active_window():
    """resourceClass of KWin's active window ("" if none), via a one-off KWin script."""
    since, marker = now(), f"WM-ACTIVE-{time.time_ns()}"
    js = pathlib.Path(tempfile.mkdtemp()) / "active.js"
    js.write_text(f'var w = workspace.activeWindow; console.info("{marker} " + (w ? w.resourceClass : ""));')
    call = ["dbus-send", "--session", "--print-reply", "--type=method_call", "--dest=org.kde.KWin", "/Scripting"]
    name = f"wm-active-{marker}"
    sid = subprocess.run([*call, "org.kde.kwin.Scripting.loadScript", f"string:{js}", f"string:{name}"],
                         capture_output=True, text=True).stdout.split()[-1]
    subprocess.run(["dbus-send", "--session", "--type=method_call", "--dest=org.kde.KWin",
                    f"/Scripting/Script{sid}", "org.kde.kwin.Script.run"])
    line, end = "", time.time() + 3
    while not line and time.time() < end:
        time.sleep(0.1)
        line = next((l for l in reversed(journal(since)) if marker in l), "")
    subprocess.run([*call, "org.kde.kwin.Scripting.unloadScript", f"string:{name}"], capture_output=True)
    return line.split(marker, 1)[1].strip() if line else ""


def set_panel_height(height):
    """The first panel's thickness. Hidden desktop only: evaluateScript can
    crash a plasmashell that has a panel without a screen."""
    assert HIDDEN, "only on a hidden desktop"
    subprocess.run(["busctl", "--user", "call", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell",
                    "evaluateScript", "s", f"panels()[0].height = {height};"], check=True, capture_output=True)
    time.sleep(1.5)


class FakeProgress:
    """Job progress on the test window's task button, as an app sends it.

    Apps report progress (copying, downloading) with the Unity LauncherEntry
    D-Bus signal for their .desktop file. The test window (app id
    org.qt-project.qml) has none, so a hidden one is put in place for the
    duration and removed afterwards, with the progress cleared:

        with FakeProgress() as job:
            job.set(0.45)
    """

    APP_ID = "org.qt-project.qml"
    NAME = "Windows Modern progress test"   # a group's button is named after the app

    def __init__(self, icon="system-file-manager"):
        self.icon = icon
        self.desktop = pathlib.Path.home() / ".local/share/applications" / f"{self.APP_ID}.desktop"

    def __enter__(self):
        if self.desktop.exists():
            raise RuntimeError(f"{self.desktop} exists already: not ours, not touching it")
        self.desktop.parent.mkdir(parents=True, exist_ok=True)
        self.desktop.write_text(f"[Desktop Entry]\nType=Application\nName={self.NAME}\n"
                                f"Exec=true\nIcon={self.icon}\nNoDisplay=true\n")
        subprocess.run(["kbuildsycoca6"], capture_output=True)
        return self

    def set(self, fraction, visible=True):
        """Progress 0.0–1.0; visible=False ends the job."""
        subprocess.run(["gdbus", "emit", "--session", "--object-path", "/", "--signal",
                        "com.canonical.Unity.LauncherEntry.Update", f"application://{self.APP_ID}.desktop",
                        f"{{'progress': <{float(fraction)}>, 'progress-visible': <{str(visible).lower()}>}}"],
                       check=True, capture_output=True)

    def __exit__(self, *exc):
        try:
            self.set(0, visible=False)
        finally:
            self.desktop.unlink(missing_ok=True)
            subprocess.run(["kbuildsycoca6"], capture_output=True)
