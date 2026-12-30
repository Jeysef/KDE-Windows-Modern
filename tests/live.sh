#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  live.sh — every live test, each suite on its own hidden desktop, at
#  the same time. Your own desktop, mouse and keyboard are not involved.
#
#  Usage: tests/live.sh [--out DIR] [SUITE ...]
#  Suites: panel start icontasks homeapplets lockscreen windowswitcher snaplayouts shortcuts
#  Logs and screenshots: DIR/<suite>.log and DIR/<suite>/ (default: /tmp/windows-modern-live)
# ───────────────────────────────────────────────────────────────────
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
out=/tmp/windows-modern-live
[ "${1:-}" != --out ] || { out="$2"; shift 2; }
out="$(mkdir -p "$out" && cd "$out" && pwd)"

declare -A run=(
    [start]="tests/panel/e2e.py --out $out/start start-meta start-click start-hover start-scrollbar"
    [panel]="tests/panel/e2e.py --out $out/panel show-desktop tray-order tray-pages clock calendar-scroll quick-settings flyout-scroll flyout-hover"
    [icontasks]="tests/icontasks/e2e.py --out $out/icontasks"
    [homeapplets]="tests/icontasks/e2e.py --out $out/homeapplets"
    [lockscreen]="tests/lockscreen/e2e.py --shell org.kde.plasma.desktop"
    [windowswitcher]="bash -c 'tests/windowswitcher/e2e.py --out $out/windowswitcher && tests/windowswitcher/e2e.py --scenario close-buttons --out $out/windowswitcher'"
    [snaplayouts]="tests/snaplayouts/e2e.py --out $out/snaplayouts"
    [shortcuts]="tests/shortcuts/e2e.py --out $out/shortcuts"
)
[ $# -gt 0 ] || set -- start panel icontasks homeapplets lockscreen windowswitcher snaplayouts shortcuts
for s in "$@"; do [ -n "${run[$s]:-}" ] || { echo "unknown suite: $s (${!run[*]})"; exit 2; }; done

declare -A pid=()
trap 'kill "${pid[@]}" 2>/dev/null; exit 130' INT TERM
for s in "$@"; do
    # homeapplets: the taskbar as installed on image-based systems (Bazzite).
    home=0; [ "$s" != homeapplets ] || home=1
    eval "WM_HOME_APPLETS=$home tests/e2e/hidden.sh ${run[$s]}" > "$out/$s.log" 2>&1 &
    pid[$s]=$!
done
failed=0
for s in "$@"; do
    if wait "${pid[$s]}"; then
        echo "✓ $s ($(grep -c '^  PASS' "$out/$s.log") checks)"
    else
        failed=1
        echo "✗ $s — $out/$s.log"
        grep -E "^scenario|FAIL|Error|did not" "$out/$s.log" | grep -B1 -E "FAIL|Error|did not" | sed 's/^/    /'
    fi
done
exit $failed
