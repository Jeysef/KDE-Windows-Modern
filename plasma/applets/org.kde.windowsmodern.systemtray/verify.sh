#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  verify.sh — check system tray is installed and working correctly
#  Exits 1 if any check fails.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

APP_ID="org.kde.windowsmodern.systemtray"
PLUGIN_DIR="$(bash "$(dirname "$0")/../../../scripts/qt-plugin-dir.sh" || echo /usr/lib64/qt6/plugins)"
SO_PATH="${PLUGIN_DIR}/plasma/applets/${APP_ID}.so"
HOME_APPLETS="$(dirname "$0")/../../../scripts/home-applets.sh"
IN_HOME=0
# In the home folder on image-based systems (read-only /usr).
if [ -f "$(bash "$HOME_APPLETS" path "$APP_ID")" ] || bash "$HOME_APPLETS" needed; then
    IN_HOME=1
    SO_PATH="$(bash "$HOME_APPLETS" path "$APP_ID")"
fi
KPACKAGE_PATH="/usr/share/plasma/plasmoids/${APP_ID}"
LOCAL_KPACKAGE="$HOME/.local/share/plasma/plasmoids/${APP_ID}"
LAYOUT_FILE="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"

RED="\033[31m"; GREEN="\033[32m"; RESET="\033[0m"
FAILED=0
pass() { echo -e "  ${GREEN}✓${RESET} $1"; }
fail() { echo -e "  ${RED}✗${RESET} $1"; FAILED=1; }

echo ""
echo "System Tray — health check"
echo "=========================="
echo ""

# 1. .so file
if [ -f "$SO_PATH" ]; then
    pass ".so installed at $SO_PATH"
else
    fail ".so NOT FOUND at $SO_PATH — run ./install.sh systray"
fi

# 2. No KPackage (critical: prevents dark rectangle)
if [ -d "$KPACKAGE_PATH" ] || [ -d "$LOCAL_KPACKAGE" ]; then
    fail "KPackage EXISTS — will cause dark rectangle popup"
    echo "       Remove: sudo rm -rf $KPACKAGE_PATH $LOCAL_KPACKAGE"
else
    pass "No KPackage (dark rectangle prevented)"
fi

# 3. Layout config
if grep -q "plugin=${APP_ID}" "$LAYOUT_FILE" 2>/dev/null; then
    pass "Panel layout includes ${APP_ID}"
else
    fail "${APP_ID} not in panel layout"
fi

if grep -q "plugin=metadata" "$LAYOUT_FILE" 2>/dev/null; then
    fail "Corrupted plugin=metadata entry in layout — will cause loading error"
else
    pass "No corrupted plugin=metadata"
fi

# 4. Symbols
if [ -f "$SO_PATH" ]; then
    for sym in SYSTEM_TRAY DBUSMENUQT; do
        if nm -D "$SO_PATH" 2>/dev/null | grep -c "_Z.*${sym}v" >/dev/null; then
            pass "Symbol ${sym} defined"
        else
            fail "Symbol ${sym} UNDEFINED — .so won't load"
        fi
    done
fi

# 5. It loads with the installed Qt and Plasma (an update can break that)
if [ -f "$SO_PATH" ]; then
    if problems="$(bash "$(dirname "$0")/../../../scripts/binary-loads.sh" "$SO_PATH")"; then
        pass "Plugin loads with the installed Qt and Plasma"
    else
        fail "Plugin does NOT load (Qt or Plasma was updated since it was built):"
        echo "       $(head -1 <<< "$problems")"
    fi
fi

# In the home folder: plasmashell has to be told where to look
if [ "$IN_HOME" = 1 ]; then
    if [[ "$(systemctl --user show plasma-plasmashell.service -p Environment 2>/dev/null)" == *"${SO_PATH%/plasma/applets/*}"* ]]; then
        pass "Plasma loads applets from the home folder"
    else
        fail "Plasma does not look in ${SO_PATH%/plasma/applets/*}"
    fi
fi

# 6. Recent errors (needs a running user session; reports 0 otherwise)
errors=$(journalctl --user -u plasma-plasmashell.service --since "1 minute ago" --no-pager 2>/dev/null \
    | grep -c "error.*${APP_ID}\|Cannot load.*${APP_ID}\|undefined symbol.*${APP_ID}" || true)
if [ "${errors:-0}" -eq 0 ]; then
    pass "No recent loading errors in plasmashell"
else
    fail "$errors recent loading errors in plasmashell"
fi

echo ""
if [ "$FAILED" -ne 0 ]; then
    echo "To fix issues: ./install.sh systray  (or: cd plasma/applets/${APP_ID} && ./dev.sh)"
    exit 1
fi
echo "System Tray OK."
