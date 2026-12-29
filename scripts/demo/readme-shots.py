#!/usr/bin/env python3
"""README screenshots, taken in the demo session (scripts/demo/demo-session.sh).

Usage: scripts/demo/demo-session.sh run python3 scripts/demo/readme-shots.py \\
           OUT_DIR VARIANT [--readme] [SHOT ...]
  VARIANT  dark or light: the variant installed in the demo home
           (demo-session.sh install all --dark|--light, then up).
  SHOT     desktop start allapps tray calendar windows startwindows preview
           (default: all of them).
  --readme also copy each shot over its View-N.png in the repository.

The demo KWin window is fullscreen on the real screen, so the real pointer
(a uinput device) maps 1:1 onto the demo desktop. Real input only moves and
clicks the pointer; panel popups are pressed through the demo's AT-SPI.
Hands off the mouse while it runs.
"""
import os
import pathlib
import shutil
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests"))
import gi  # noqa: E402

gi.require_version("Atspi", "2.0")
from gi.repository import Atspi  # noqa: E402

from e2e import a11y  # noqa: E402
from e2e.session import screenshot  # noqa: E402
os.environ.setdefault("WM_REAL_DESKTOP", "1")       # uses your mouse, see the usage above
from e2e.vinput import VirtualInput  # noqa: E402

DEMO = ROOT / "scripts" / "demo" / "demo-session.sh"
ALL = ["desktop", "start", "allapps", "tray", "calendar", "windows", "startwindows", "preview"]
# README file for each (variant, shot); scripts/capture-screenshots.sh has the same plan.
README = {
    ("dark", "desktop"): 1, ("light", "desktop"): 2,
    ("dark", "start"): 3, ("light", "start"): 9,
    ("dark", "allapps"): 12, ("light", "allapps"): 6,
    ("dark", "startwindows"): 10, ("light", "startwindows"): 11,
    ("dark", "tray"): 4, ("light", "tray"): 7,
    ("dark", "windows"): 5, ("light", "windows"): 8,
    ("dark", "preview"): 13, ("light", "preview"): 14,
    ("dark", "calendar"): 15, ("light", "calendar"): 16,
}
REST = (1750, 150)                      # pointer rest: empty desktop, away from every popup
HOST_BUS = f"unix:path=/run/user/{os.getuid()}/bus"

args = [a for a in sys.argv[1:] if a != "--readme"]
to_readme = "--readme" in sys.argv
if len(args) < 2 or args[1] not in ("dark", "light"):
    sys.exit(__doc__)
out = pathlib.Path(args[0]).resolve()
out.mkdir(parents=True, exist_ok=True)
variant = args[1]
chosen = args[2:] or ALL


def kwin(js):
    f = out / "shot.js"
    f.write_text(js)
    subprocess.run([str(DEMO), "kwinjs", str(f)], check=True)


def place_windows(minimized):
    kwin("for (const w of workspace.windowList()) if (w.normalWindow) w.minimized = %s;"
         % ("true" if minimized else "false"))
    if not minimized:
        place = pathlib.Path(os.environ["WM_DEMO_DIR"]) / "place.js"
        subprocess.run([str(DEMO), "kwinjs", str(place)], check=True)
    time.sleep(0.8)


def node(name, role="button"):
    n = next((n for n in a11y.nodes("plasmashell") if n.name == name and n.role == role and n.showing), None)
    if not n:
        raise RuntimeError(f"{name} not found")
    return n


def press(name):
    """Activate a button inside a popup through AT-SPI (popup coordinates are not screen ones)."""
    found = [n for n in a11y.nodes("plasmashell") if n.name == name and n.role == "button" and n.rect[2] > 0]
    n = next((n for n in found if n.showing), found[0] if found else None)
    if not n:
        raise RuntimeError(f"{name} not found")
    Atspi.Action.do_action(n.acc, 0)


def real_locked():
    """The real session's lock state (real input goes to its lock screen then)."""
    r = subprocess.run(["dbus-send", f"--bus={HOST_BUS}", "--print-reply",
                        "--dest=org.freedesktop.ScreenSaver", "/ScreenSaver",
                        "org.freedesktop.ScreenSaver.GetActive"], capture_output=True, text=True).stdout
    return "true" in r.split("boolean")[-1]


def pointer(x, y, steps=10):
    if real_locked():
        raise SystemExit("the real session is locked: no real input")
    vi.move_to(x, y, steps=steps)


def launcher():
    """Open/close Start with a real click on its button (opening it over D-Bus, like the
    Win key, highlights the first pinned app), then rest the pointer away from the menu."""
    x, y = node("Start").centre
    pointer(x, y, steps=14)
    time.sleep(0.3)
    vi.click()
    time.sleep(0.4)
    pointer(*REST)


def shot(name):
    path = out / f"{variant}-{name}.png"
    screenshot(path)
    print("captured", name, flush=True)
    if to_readme and (variant, name) in README:
        shutil.copyfile(path, ROOT / f"View-{README[(variant, name)]}.png")


# Real input reaches the demo only while its window covers the real screen.
if subprocess.run([str(DEMO), "check"]).returncode != 0:
    sys.exit("the demo window is not fullscreen: no real input (run demo-session.sh up)")

vi = VirtualInput()
try:
    with a11y.enabled():
        time.sleep(2)
        vi.announce()
        pointer(*REST)
        for s in chosen:
            place_windows(minimized=s in ("desktop", "start", "allapps", "tray", "calendar"))
            pointer(*REST)
            time.sleep(0.6)
            if s == "desktop":
                shot("desktop")
            elif s in ("start", "startwindows"):
                launcher(); time.sleep(1.4); shot(s); launcher(); time.sleep(0.8)
            elif s == "allapps":
                launcher(); time.sleep(1.4); press("All apps"); time.sleep(1.0)
                shot("allapps"); launcher(); time.sleep(0.8)
            elif s == "tray":                   # a real click (an AT-SPI press leaves a focus highlight)
                x, y = node("Show hidden icons").centre
                pointer(x, y, steps=14); time.sleep(0.3); vi.click(); time.sleep(1.5)
                pointer(*REST); time.sleep(0.5)
                shot("tray"); press("Close popup"); time.sleep(0.8)
            elif s == "calendar":
                Atspi.Action.do_action(node("Clock").acc, 0); time.sleep(1.4)
                days = [n for n in a11y.nodes("plasmashell") if n.role == "button" and n.name.split(",")[0] == "26"]
                if days:                        # this month's 26th
                    Atspi.Action.do_action(max(days, key=lambda n: n.rect[1]).acc, 0)
                    time.sleep(0.8)
                shot("calendar"); Atspi.Action.do_action(node("Clock").acc, 0); time.sleep(0.8)
            elif s == "windows":
                shot("windows")
            elif s == "preview":
                x, y = node("Dolphin").centre
                pointer(x, y, steps=14); pointer(x + 2, y + 1, steps=3); time.sleep(1.8)
                shot("preview"); pointer(*REST); time.sleep(0.8)
        place_windows(minimized=False)
finally:
    vi.close()
