#!/usr/bin/env python3
"""Give the logout screen white text, in light mode too.

Usage: logout-colors.py <logout-dir>

The lock screen overlay carries a copy of Plasma's logout screen
(install-sessionlock.sh). Plasma draws it over a dimmed, near-black desktop
with the Complementary colour set, but the logout greeter takes that set's
colours from the Button group (seen on Plasma 6.8): with Windows Modern
Light that is dark grey text on the dark backdrop, unreadable. Like our
lock screen, the logout screen keeps white text in both modes.

After each `Kirigami.Theme.colorSet: Kirigami.Theme.Complementary` line this
adds explicit text colours. Running it twice changes nothing. Exits 1 when
no such line is found (Plasma changed its logout screen: look again).
"""
import pathlib
import re
import sys

MARKER = "// Windows Modern: white text"
COLORSET = re.compile(r"^(\s*)Kirigami\.Theme\.colorSet:\s*Kirigami\.Theme\.Complementary\s*$")


def patch(path):
    lines = path.read_text(encoding="utf-8").splitlines(keepends=True)
    out, added = [], 0
    for i, line in enumerate(lines):
        out.append(line)
        m = COLORSET.match(line)
        if not m:
            continue
        if i + 1 < len(lines) and MARKER in lines[i + 1]:
            added += 1  # already patched
            continue
        indent = m.group(1)
        out += [
            f"{indent}{MARKER} over the dimmed desktop, in light mode too (scripts/theme/logout-colors.py)\n",
            f'{indent}Kirigami.Theme.textColor: "white"\n',
            f"{indent}Kirigami.Theme.disabledTextColor: Qt.rgba(1, 1, 1, 0.6)\n",
        ]
        added += 1
    path.write_text("".join(out), encoding="utf-8")
    return added


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__.splitlines()[2])
    root = pathlib.Path(sys.argv[1])
    total = sum(patch(p) for p in sorted(root.glob("*.qml")))
    if total == 0:
        print(f"logout-colors: no Complementary colour set in {root}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
