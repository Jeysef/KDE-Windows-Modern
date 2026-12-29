#!/usr/bin/env python3
"""End-to-end tests of the taskbar (Icon Tasks) inside the running session.

Drives real input (uinput), finds the taskbar through AT-SPI, and reads what
a disposable test window received.

  focus  Issue #14: hovering a taskbar icon must not take keyboard focus
         from the window the user is typing in.
  shortcut  Win+1..9 activates the Nth taskbar entry (Plasma 6.8 moved these
         shortcuts into the task manager; the fork registers them itself).
  preview  Two grouped windows: clicking a window preview activates that
         window; the close button on a preview closes only its window.
  group  #38: an app with two windows shows a second plate behind its
         button (gone again with one window); Ctrl+click cycles through
         the group's windows.
  progress  A job's progress (copying, downloading) is a green bar under
         the icon, as on Windows 11, not a bar across the icon; with two
         windows too.

  spacing  #42: the icon sits in the middle of the space above the bar, not
         on the bar, at 34, 48 and 50 px (hidden desktop only: it resizes
         the panel).

Before each scenario the pointer wiggles in circles: hands off the mouse.
A scenario that fails is announced and retried once.

Nothing here changes system state: the only window opened is the test
window, and it is closed again. The progress scenario adds a hidden
.desktop file for it while it runs (tests/e2e/taskbar.py FakeProgress).

Usage: tests/icontasks/e2e.py [--out DIR] [SCENARIO ...]  (default: all)
"""
import argparse
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))

from evdev import ecodes as e  # noqa: E402
from PIL import Image  # noqa: E402

from e2e import a11y  # noqa: E402
from e2e.session import HIDDEN, Checks, screenshot  # noqa: E402
from e2e.taskbar import FakeProgress, active_window, set_panel_height, task_buttons  # noqa: E402
from e2e.testwindow import TestWindow, place  # noqa: E402
from e2e.vinput import VirtualInput  # noqa: E402

WIN_X, WIN_Y = 300, 200          # where the test window is put (frame top-left)


def focus(vi, out, c):
    """#14: hovering a taskbar icon must leave typing in the focused window.

    Hovers an app's button long enough for its window preview to open: the
    preview is what took the keyboard (a Wayland toplevel without a tooltip
    role), not only QML focus.
    """
    win = TestWindow()
    try:
        c.check(win.wait(lambda s: s["active"], 6), "test window opens focused")
        place(win.proc.pid, WIN_X, WIN_Y, out)
        vi.move_to(WIN_X + 320, WIN_Y + 220)
        vi.click()
        time.sleep(0.4)
        vi.type_text("before")
        c.check(win.wait(lambda s: s.get("typed") == "before"),
                f"typing reaches the window (got {win.state.get('typed')!r})")

        owner = active_window()
        c.check(owner != "", f"KWin reports an active window ({owner!r})")
        others = [b for b in task_buttons() if "WM-SHORTCUTS-E2E" not in b.name] or task_buttons()
        c.check(bool(others), f"an app button to hover ({[b.name[:20] for b in others]})")
        if not others:
            return
        x, y = others[0].centre
        vi.move_to(x, y)
        time.sleep(0.6)
        vi.move_to(x + 3, y + 2, steps=3)   # a real hover, not one motion event
        time.sleep(1.2)                     # the window preview is open now
        during = active_window()
        c.check(during == owner, f"the preview does not become the active window "
                                 f"(active while hovering: {during!r}, before: {owner!r})")
        vi.type_text("after")
        c.check(win.wait(lambda s: s.get("typed") == "beforeafter"),
                f"after hovering a task, typing still reaches the window "
                f"(got {win.state.get('typed')!r}, active={win.state.get('active')})")
    finally:
        vi.move_to(WIN_X + 320, WIN_Y + 220)   # off the taskbar: close its tooltip
        win.close()


def shortcut(vi, out, c):
    """Win+N activates the Nth task: on the active window's own task it minimizes, again restores."""
    win = TestWindow()
    try:
        c.check(win.wait(lambda s: s["active"], 6), "test window opens focused")
        time.sleep(1.0)                                  # its task button appears
        buttons = task_buttons()
        names = [b.name for b in buttons]
        index = next((i for i, n in enumerate(names) if "WM-SHORTCUTS-E2E" in n or n.lower().startswith("qml")), None)
        c.check(index is not None and index < 9, f"test window has a taskbar button among the first 9 ({names})")
        if index is None or index >= 9:
            return
        key = getattr(e, f"KEY_{index + 1}")
        for expect_active, what in ((False, "minimizes"), (True, "restores")):
            vi.key(e.KEY_LEFTMETA, True)
            vi.tap(key, after=0.1)
            vi.key(e.KEY_LEFTMETA, False)
            c.check(win.wait(lambda s: s["active"] == expect_active, 3),
                    f"Win+{index + 1} {what} the test window (active={win.state.get('active')})")
    finally:
        win.close()


CARD_MARGIN = 8     # popup edge to card, card edge to its thumbnail/title (cardPadding)
CLOSE_SIZE = 22     # the close button (iconSizes.smallMedium)


def preview_popup(vi, button, out):
    """Hover a task button until its preview popup shows; return the popup's (left, top, right, bottom).

    The popup is found in a screenshot: its bottom margin, just above the
    panel, is one flat colour; walk along it to the sides and up its edge.
    """
    # Reveal an auto-hiding panel the way a user does, from the bottom edge,
    # then look the button up again: a hidden panel reports stale geometry.
    vi.push_bottom_edge(button.centre[0], button.rect[1] + button.rect[3])
    time.sleep(0.5)
    button = min((b for b in task_buttons() if b.name == button.name), key=lambda b: b.rect[2], default=button)
    x, y = button.centre
    vi.move_to(x, y)
    vi.move_to(x + 2, y + 1, steps=3)
    time.sleep(1.6)
    shot = out / "preview.png"
    screenshot(shot)
    im = Image.open(shot).convert("RGB")
    shot.unlink()
    same = lambda p: all(abs(a - b) <= 3 for a, b in zip(p, bg))  # noqa: E731
    # How far above the button the margin is depends on the panel's height:
    # it is the widest flat row there that is not the panel itself.
    left = right = x
    row = button.rect[1] - 10
    for r in range(button.rect[1] - 14, button.rect[1]):
        bg = im.getpixel((x, r))
        a = b = x
        while a > 0 and same(im.getpixel((a - 1, r))):
            a -= 1
        while b < im.width - 1 and same(im.getpixel((b + 1, r))):
            b += 1
        if right - left < b - a < im.width * 3 / 4:
            left, right, row = a, b, r
    bg = im.getpixel((x, row))
    top = row
    while top > 0 and same(im.getpixel((left + 4, top - 1))):
        top -= 1
    bottom = row
    while same(im.getpixel((x, bottom + 1))):
        bottom += 1
    return left, top, right, bottom


def preview(vi, out, c):
    """Two test windows share one task button; click a preview, then close the other with its X."""
    first, second = TestWindow(), None
    try:
        c.check(first.wait(lambda s: s["active"], 6), "first test window opens focused")
        place(first.proc.pid, 120, 120, out, size=(1000, 600))
        second = TestWindow()
        c.check(second.wait(lambda s: s["active"], 6), "second test window opens focused")
        place(second.proc.pid, 700, 160, out, size=(500, 600))
        c.check(first.wait(lambda s: not s["active"], 3), "the first window is not active now")
        time.sleep(1.0)
        # The narrowest match: AT-SPI can also report a node spanning the row.
        button = min((b for b in task_buttons()
                      if "WM-SHORTCUTS-E2E" in b.name or b.name.lower().startswith("qml")),
                     key=lambda b: b.rect[2], default=None)
        c.check(button is not None, f"the test windows have a taskbar button ({[b.name[:20] for b in task_buttons()]})")
        if button is None:
            return
        left, top, right, bottom = preview_popup(vi, button, out)
        c.check(right - left > 300 and bottom - top > 120,
                f"the preview popup shows two cards ({left}, {top}, {right}, {bottom})")
        # Into the first card's thumbnail (the cards follow model order: first window first).
        vi.move_to(left + 3 * CARD_MARGIN, bottom - 6 * CARD_MARGIN, steps=8)
        time.sleep(0.5)
        vi.click()
        c.check(first.wait(lambda s: s["active"], 3),
                f"clicking the first preview activates its window (active={first.state.get('active')})")
        vi.move_to(960, 300, steps=8)
        time.sleep(0.8)

        left, top, right, bottom = preview_popup(vi, button, out)
        vi.move_to(right - 5 * CARD_MARGIN, bottom - 6 * CARD_MARGIN, steps=8)   # the second card
        time.sleep(0.6)
        # Its centre is 16 to 27 px from the corner, depending on the popup's own margin.
        vi.move_to(right - CLOSE_SIZE, top + CLOSE_SIZE, steps=6)
        time.sleep(0.5)
        vi.click()
        try:
            second.proc.wait(timeout=4)
            closed = True
        except Exception:  # noqa: BLE001 — still running
            closed = False
        c.check(closed, "the second preview's close button closes its window")
        c.check(first.proc.poll() is None, "the first window stays open")
    finally:
        vi.move_to(960, 300)
        for win in (first, second):
            if win and win.proc.poll() is None:
                win.close()


def test_button():
    """The test windows' task button (the narrowest match: AT-SPI can also
    report a node spanning the row), or None."""
    return min((b for b in task_buttons()
                if "WM-SHORTCUTS-E2E" in b.name or b.name.lower().startswith("qml") or b.name == FakeProgress.NAME),
               key=lambda b: b.rect[2], default=None)


def stacked(vi, out, name):
    """Whether the test windows' button draws the rear plate of a group.

    Reads one pixel row across the right half of the button, above the
    icon: a group's front plate, a transparent gap (panel colour), then the
    rear plate's edge. A single window's plate (if any) has no gap.
    Returns (stacked, profile) and keeps the button's picture in `out`.
    """
    button = test_button()
    vi.push_bottom_edge(button.centre[0], button.rect[1] + button.rect[3])
    button = test_button()
    shot = out / "group.png"
    screenshot(shot)
    im = Image.open(shot).convert("L")
    shot.unlink()
    x, y, w, h = button.rect
    im.crop((x - 8, y - 4, x + w + 8, y + h + 4)).resize(((w + 16) * 4, (h + 8) * 4), Image.NEAREST) \
        .save(out / f"group-{name}.png")
    side = max(0, min(w - 4, h - 4, 40))      # the stack's square (Task.qml)
    cx, row = x + w // 2, y + (h - side) // 2 + 6
    profile = [im.getpixel((cx + dx, row)) for dx in range(side // 2 - 12, side // 2 + 3)]
    bg = im.getpixel((x + w + 4, row))        # the panel beside the button
    near = lambda v: abs(v - bg) <= 2         # noqa: E731
    # plate (not panel) … gap (panel) … rear edge (not panel) … panel
    runs = []
    for v in profile:
        kind = near(v)
        if not runs or runs[-1] != kind:
            runs.append(kind)
    return runs[:4] == [False, True, False, True], profile


def group(vi, out, c):
    """#38: two windows of an app draw a second plate behind the button; Ctrl+click cycles them."""
    first, second = TestWindow(), None
    try:
        c.check(first.wait(lambda s: s["active"], 6), "first test window opens focused")
        place(first.proc.pid, 120, 120, out, size=(700, 500))
        time.sleep(1.0)
        if test_button() is None:
            c.check(False, f"the test window has a taskbar button ({[b.name[:20] for b in task_buttons()]})")
            return
        one, profile = stacked(vi, out, "one")
        c.check(not one, f"one window: no rear plate (row {profile})")
        vi.move_to(960, 300)

        second = TestWindow()
        c.check(second.wait(lambda s: s["active"], 6), "second test window opens focused")
        place(second.proc.pid, 700, 160, out, size=(500, 500))
        time.sleep(1.0)
        two, profile = stacked(vi, out, "two")
        c.check(two, f"two windows: a rear plate behind the button (row {profile})")
        # The bar under the icon is a thin line, not covered by Plasma's "+"
        # group badge (a 9 px circle at 48 px).
        picture = Image.open(out / "group-two.png").convert("RGB")      # 4x, 8 and 4 px of margin
        mid, tall = picture.width // 2 // 4 * 4 + 2, picture.height // 4 - 8
        lit = [y for y in range(tall * 3 // 4, tall) if max(picture.getpixel((mid, (y + 4) * 4 + 2))) > 120]
        c.check(0 < len(lit) <= 5, f"the bar under the icon is not covered by a badge ({len(lit)} px high)")

        button = test_button()
        x, y = button.centre
        vi.move_to(x, y, steps=4)
        for expect, other in ((first, second), (second, first)):
            vi.key(e.KEY_LEFTCTRL, True)
            vi.click()
            vi.key(e.KEY_LEFTCTRL, False)
            c.check(expect.wait(lambda s: s["active"], 3) and other.wait(lambda s: not s["active"], 2),
                    f"Ctrl+click activates the group's other window (first={first.state.get('active')},"
                    f" second={second.state.get('active')})")
            time.sleep(0.5)
        vi.move_to(960, 300)

        second.close()
        time.sleep(1.5)
        again, profile = stacked(vi, out, "closed")
        c.check(not again, f"one window again: the rear plate is gone (row {profile})")
    finally:
        vi.move_to(960, 300)
        for win in (first, second):
            if win and win.proc.poll() is None:
                win.close()


def green_box(vi, out, name):
    """Rows and columns (relative to the button) where the button is green."""
    button = test_button()
    vi.push_bottom_edge(button.centre[0] + 300, button.rect[1] + button.rect[3])
    vi.move_to(button.centre[0] + 300, button.rect[1] + button.rect[3] - 4, steps=3)
    time.sleep(0.6)
    button = test_button()
    shot = out / "progress.png"
    screenshot(shot)
    im = Image.open(shot).convert("RGB")
    shot.unlink()
    x, y, w, h = button.rect
    im.crop((x - 8, y - 4, x + w + 8, y + h + 4)).resize(((w + 16) * 4, (h + 8) * 4), Image.NEAREST) \
        .save(out / f"progress-{name}.png")
    # A row counts with 3 or more green pixels: an icon's anti-aliased
    # edge can have a single greenish one.
    rows, cols = set(), set()
    for dy in range(h):
        green = [dx for dx in range(w) if (lambda r, g, b: g - max(r, b) > 25)(*im.getpixel((x + dx, y + dy)))]
        if len(green) >= 3:
            rows.add(dy)
            cols.update(green)
    return rows, cols, h


def progress(vi, out, c):
    """A job's progress is a green bar under the icon; with two windows the rear plate stays."""
    first = second = None
    with FakeProgress() as job:
        try:
            first = TestWindow()
            c.check(first.wait(lambda s: s["active"], 6), "test window opens focused")
            place(first.proc.pid, 200, 150, out, size=(600, 400))
            time.sleep(1.5)
            if test_button() is None:
                c.check(False, f"the test window has a taskbar button ({[b.name[:20] for b in task_buttons()]})")
                return

            def bar(fraction, name):
                job.set(fraction)
                time.sleep(0.5)
                rows, cols, h = green_box(vi, out, name)
                c.check(bool(rows), f"{name}: the button shows green")
                if rows:
                    c.check(min(rows) >= h - 9, f"{name}: the green is a bar at the bottom, not across the icon"
                                                f" (rows {min(rows)}–{max(rows)} of {h})")
                return max(cols) - min(cols) + 1 if cols else 0

            low, high = bar(0.3, "30"), bar(0.8, "80")
            c.check(high > low * 1.5, f"80 % is wider than 30 % ({low} → {high} px)")

            second = TestWindow()
            c.check(second.wait(lambda s: s["active"], 6), "second test window opens focused")
            place(second.proc.pid, 700, 160, out, size=(500, 400))
            time.sleep(1.0)
            bar(0.6, "group-60")
            two, profile = stacked(vi, out, "progress-group")
            c.check(two, f"two windows: the rear plate shows with the bar (row {profile})")

            job.set(0, visible=False)
            time.sleep(0.5)
            rows, _, _ = green_box(vi, out, "done")
            c.check(not rows, "the job ended: no green left")
        finally:
            vi.move_to(960, 300)
            for win in (first, second):
                if win and win.proc.poll() is None:
                    win.close()


def spacing(vi, out, c):
    """#42: a full-size icon is as far from the bar as from the top of its plate."""
    if not HIDDEN:
        print("  SKIP  spacing resizes the panel: hidden desktop only")
        return
    icon = out / "square.png"
    Image.new("RGB", (64, 64), (255, 0, 0)).save(icon)
    win = None
    try:
        with FakeProgress(icon):
            win = TestWindow()
            c.check(win.wait(lambda s: s["active"], 6), "test window opens focused")
            place(win.proc.pid, 200, 150, out, size=(600, 400))
            for height in (34, 50, 48):         # 48 last: the hidden panel's own
                set_panel_height(height)
                button = test_button()
                shot = out / "spacing.png"
                screenshot(shot)
                im = Image.open(shot).convert("RGB")
                shot.unlink()
                x, y, w, h = button.rect
                im.crop((x - 8, y - 4, x + w + 8, y + h + 4)).resize(((w + 16) * 4, (h + 8) * 4), Image.NEAREST) \
                    .save(out / f"spacing-{height}.png")
                column = [im.getpixel((x + w // 2, y + dy)) for dy in range(h)]
                red = [dy for dy, (r, g, b) in enumerate(column) if r > 200 and g < 60 and b < 60]
                blue = [dy for dy, (r, g, b) in enumerate(column) if b > 150 and r < 120]
                c.check(bool(red) and bool(blue), f"{height} px: icon and bar are found")
                if not red or not blue:
                    continue
                above, below = min(red) - 2, min(blue) - max(red) - 1       # the plate starts 2 px down
                c.check(below >= 2 and abs(above - below) <= 1,
                        f"{height} px: the {len(red)} px icon has {above} px above and {below} px to the bar")
    finally:
        if win:
            win.close()
        icon.unlink(missing_ok=True)


SCENARIOS = {"focus": focus, "shortcut": shortcut, "preview": preview, "group": group, "progress": progress,
             "spacing": spacing}


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--out", type=pathlib.Path, default=pathlib.Path("icontasks-e2e"))
    parser.add_argument("scenarios", nargs="*", metavar="SCENARIO", help=" ".join(SCENARIOS))
    args = parser.parse_args()
    unknown = [s for s in args.scenarios if s not in SCENARIOS]
    if unknown:
        parser.error(f"unknown scenario(s): {', '.join(unknown)}")
    args.out = args.out.resolve()
    args.out.mkdir(parents=True, exist_ok=True)

    failed = []
    with a11y.enabled():
        time.sleep(2)
        vi = VirtualInput()
        try:
            for name in args.scenarios or list(SCENARIOS):
                for attempt in (1, 2):
                    print(f"scenario {name}" + (" (retry)" if attempt == 2 else ""))
                    vi.announce()
                    checks = Checks()
                    try:
                        SCENARIOS[name](vi, args.out, checks)
                    except Exception as ex:  # noqa: BLE001 — report, then retry
                        checks.check(False, f"{name} raised {ex!r}")
                    if not checks.failures:
                        break
                else:
                    failed.append(name)
        finally:
            vi.close()

    print(f"FAILED: {', '.join(failed)}" if failed else "ALL PASSED")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
