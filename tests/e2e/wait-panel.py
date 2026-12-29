#!/usr/bin/env python3
"""Wait until the panel's items are on screen and have stopped moving (hidden.sh)."""
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
from e2e import a11y  # noqa: E402

deadline, before = time.time() + 30, None
while time.time() < deadline:
    try:
        now = [(n.name, n.rect) for n in a11y.nodes("plasmashell") if n.role == "button" and n.rect[2] > 0]
    except RuntimeError:
        now = None
    names = {name for name, _ in now or ()}
    if {"Start", "Show desktop"} <= names and now == before:
        sys.exit(0)
    before = now
    time.sleep(0.4)
sys.exit(1)
