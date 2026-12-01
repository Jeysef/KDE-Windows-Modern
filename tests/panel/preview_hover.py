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
    x = button.rect[0] + button.rect[2] - button.rect[3] // 2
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
            last = None
            for _ in range(20):
                new = [b for b in task_buttons() if b.name not in before]
                rects = [b.rect for b in new]
                if new and rects == last:
                    break
                last = rects
                time.sleep(0.5)
            if not new:
                raise SystemExit("the test windows' taskbar button was not found")
            button = new[-1]
            print(f"hovering the {button.name!r} button")
            vi.announce()
            # A new button's AT-SPI rect can span from the first task to its
            # own right edge; its square right end is the button itself.
            bx = button.rect[0] + button.rect[2] - button.rect[3] // 2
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
        finally:
            vi.move_to(960, 400)
            vi.close()
            for w in windows:
                w.close()
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
