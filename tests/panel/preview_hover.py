#!/usr/bin/env python3
"""Screenshot the taskbar's window preview with a card hovered.

Opens two disposable test windows (one taskbar button, two preview cards),
hovers their button, then the first card's thumbnail, and checks that the
card's highlight reaches the popup's left, top and bottom edges as on
Windows 11 (no ring of popup background around it). Saves OUT_DIR/
preview-rest.png and preview-hover.png, cropped to the popup. No clicks.

Usage: tests/panel/preview_hover.py OUT_DIR
"""
import pathlib
import sys
import time
from types import SimpleNamespace

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))

from PIL import Image  # noqa: E402

from e2e import a11y  # noqa: E402
from e2e.session import screenshot  # noqa: E402
from e2e.taskbar import task_buttons  # noqa: E402
from e2e.testwindow import TestWindow  # noqa: E402
from e2e.vinput import VirtualInput  # noqa: E402


# widgets/tooltip.svg's fill in the dark theme.
POPUP_BG = (44, 44, 44)


def popup_box(img, button, bg):
    """The preview popup above the button, found by its frame colour bg:
    the frame margin around the cards is a uniform band of it."""
    x = button.rect[0] + button.rect[2] // 2
    y = button.rect[1] - 1
    while y > 0 and img.getpixel((x, y)) != bg:
        y -= 1
    bottom = y + 1
    row = bottom - 3                       # inside the bottom frame margin
    left = right = x
    while left > 0 and img.getpixel((left - 1, row)) == bg:
        left -= 1
    while right < img.width - 1 and img.getpixel((right + 1, row)) == bg:
        right += 1
    col = left + 3                         # inside the left frame margin
    top = row
    while top > 0 and img.getpixel((col, top - 1)) == bg:
        top -= 1
    return left, top, right + 1, bottom


def card_gaps(img, x, y, lit):
    """Gaps between the thumbnail under (x, y) and the lit card around it:
    left, right, bottom. None when (x, y) is not on a test window's blue."""
    blue = img.getpixel((x, y))
    if not blue[2] > blue[0] + 40:
        return None
    near = lambda p, q, tol: max(abs(a - b) for a, b in zip(p, q)) <= tol  # noqa: E731

    def edge(x, y, dx, dy):
        """First pixel past the thumbnail (its picture and 1-2 px rim)."""
        while near(img.getpixel((x, y)), blue, 12):
            x, y = x + dx, y + dy
        for _ in range(3):
            if near(img.getpixel((x, y)), lit, 2):
                break
            x, y = x + dx, y + dy
        return x, y

    def lit_run(x, y, dx, dy):
        n = 0
        while near(img.getpixel((x, y)), lit, 2):
            x, y, n = x + dx, y + dy, n + 1
        return n
    return (lit_run(*edge(x, y, -1, 0), -1, 0), lit_run(*edge(x, y, 1, 0), 1, 0),
            lit_run(*edge(x, y, 0, 1), 0, 1))


def main():
    out = pathlib.Path(sys.argv[1]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    with a11y.enabled():
        time.sleep(1)
        before = {b.name for b in task_buttons()}
        windows = [TestWindow(), TestWindow()]
        time.sleep(3)
        vi = VirtualInput()
        try:
            # The taskbar animates new buttons in: wait until positions settle.
            # A new window's button is added at the right end of the tasks.
            last = None
            for _ in range(20):
                buttons = task_buttons()
                rects = [b.rect for b in buttons]
                if rects == last:
                    break
                last = rects
                time.sleep(0.5)
            new = [b for b in buttons if b.name not in before]
            if not new:
                raise SystemExit("the test windows' taskbar button was not found")
            # Its own AT-SPI rect is unreliable (it can span several tasks),
            # but the other buttons' are right: it is the next square after them.
            name, h = new[-1].name, new[-1].rect[3]
            end = max(b.rect[0] + b.rect[2] for b in buttons if b.name in before) + h
            button = SimpleNamespace(rect=(end - h, new[-1].rect[1], h, h))
            print(f"hovering the {name!r} button")
            vi.announce()
            bx = button.rect[0] + button.rect[2] // 2
            by = button.rect[1] + button.rect[3] // 2
            vi.push_bottom_edge(bx, button.rect[1] + button.rect[3])
            vi.move_to(bx, by)
            time.sleep(1.8)
            screenshot(out / "full-rest.png")
            rest = Image.open(out / "full-rest.png").convert("RGB")
            left, top, right, bottom = popup_box(rest, button, POPUP_BG)
            rest.crop((left - 4, top - 4, right + 5, bottom + 1)).save(out / "preview-rest.png")
            # Onto the first card's thumbnail, then capture.
            vi.move_to(bx, by - 30, steps=6)
            vi.move_to(left + 60, (top + bottom) // 2 + 15, steps=10)
            time.sleep(0.8)
            screenshot(out / "full-hover.png")
            hover = Image.open(out / "full-hover.png").convert("RGB")
            hover.crop((left - 4, top - 4, right + 5, bottom + 1)).save(out / "preview-hover.png")
            # 3 px inside the popup's left edge, halfway down, and 3 px below
            # its top edge over the card: lit only if the highlight reaches the edge.
            frame = POPUP_BG
            edge = hover.getpixel((left + 3, (top + bottom) // 2))
            top_edge = hover.getpixel((left + 40, top + 3))
            lit = lambda p: sum(p) > sum(frame) + 15  # noqa: E731
            print(f"popup {left},{top}-{right},{bottom}; frame {frame}, hovered edge {edge}, top {top_edge}")
            ok = lit(edge) and lit(top_edge)
            print(("PASS" if ok else "FAIL") + "  the hovered card is lit up to the popup's edge")
            # The test window is solid blue: its thumbnail's gap to the lit
            # area's left, right and bottom edges must be the same.
            row = (top + bottom) // 2 + 15
            bx0 = next((x for x in range(left + 3, right) if (lambda p: p[2] > p[0] + 40)(hover.getpixel((x, row)))), left)
            gaps = card_gaps(hover, bx0 + 20, row, hover.getpixel((left + 3, (top + bottom) // 2)))
            even = gaps is not None and max(gaps) - min(gaps) <= 2
            print(("PASS" if even else "FAIL") + f"  the card's padding is even (left, right, bottom: {gaps})")
            ok = ok and even
        finally:
            vi.move_to(960, 400)
            vi.close()
            for w in windows:
                w.close()
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
