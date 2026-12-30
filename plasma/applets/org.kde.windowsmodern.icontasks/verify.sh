#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  verify.sh — check Icon Tasks is installed and working correctly
#
#  The fork deliberately reuses the stock plugin ID
#  (org.kde.plasma.icontasks). dev.sh moves the distro's stock KPackage
#  to /var/lib/windows-modern/backup/ so it cannot shadow our .so, and
#  uninstall.sh puts it back. Exits 1 if any check fails.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

APP_ID="org.kde.plasma.icontasks"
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
KPACKAGE_BACKUP="/var/lib/windows-modern/backup/plasmoids/${APP_ID}"
LOCAL_KPACKAGE="$HOME/.local/share/plasma/plasmoids/${APP_ID}"
LAYOUT_FILE="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"

RED="\033[31m"; GREEN="\033[32m"; RESET="\033[0m"
FAILED=0
pass() { echo -e "  ${GREEN}✓${RESET} $1"; }
fail() { echo -e "  ${RED}✗${RESET} $1"; FAILED=1; }

echo ""
echo "Icon Tasks — health check"
echo "========================="
echo ""

# 1. .so file
if [ -f "$SO_PATH" ]; then
    pass ".so installed at $SO_PATH"
else
    fail ".so NOT FOUND at $SO_PATH — run ./install.sh icontasks"
fi

# 2. Stray local copies take precedence over the system plugin
STALE=0
for stale in "$HOME/.local/lib64/qt6/plugins/plasma/applets/${APP_ID}.so" \
             "$HOME/.local/lib/qt6/plugins/plasma/applets/${APP_ID}.so" \
             "$HOME/.local/lib64/qt6/plugins/plasma/applets/org.kde.windowsmodern.icontasks.so" \
             "$HOME/.local/lib/qt6/plugins/plasma/applets/org.kde.windowsmodern.icontasks.so" \
             "$LOCAL_KPACKAGE"; do
    if [ "$IN_HOME" = 1 ] && [ "$stale" = "$LOCAL_KPACKAGE" ]; then continue; fi   # ours, see 3
    if [ -e "$stale" ]; then
        fail "Stale local copy shadows the system plugin: $stale"
        STALE=1
    fi
done
[ "$STALE" -eq 0 ] && pass "No stale local copies"

# 3. Stock KPackage must be moved aside (it shadows the fork's .so); in the
# home folder our own package hides it instead (scripts/home-applets.sh)
if [ -f "$SO_PATH" ] && [ "$IN_HOME" = 1 ]; then
    if [ -f "$LOCAL_KPACKAGE/contents/ui/main.qml" ]; then
        pass "Our package hides the stock taskbar"
    else
        fail "No package at $LOCAL_KPACKAGE: Plasma shows its own taskbar"
    fi
elif [ -f "$SO_PATH" ]; then
    if [ -d "$KPACKAGE_PATH" ]; then
        fail "Stock KPackage present at $KPACKAGE_PATH (a distro update may have restored it)"
        echo "       Re-run ./install.sh icontasks to move it aside again."
    else
        pass "Stock KPackage moved aside"
    fi
    if [ -d "$KPACKAGE_BACKUP" ]; then
        pass "Stock KPackage backup present (restored by ./uninstall.sh icontasks)"
    else
        fail "No backup of the stock KPackage at $KPACKAGE_BACKUP"
        echo "       Uninstalling will need: sudo dnf reinstall plasma-desktop  (or your distro's equivalent)"
    fi
fi

# 4. Layout config
if grep -q "plugin=${APP_ID}" "$LAYOUT_FILE" 2>/dev/null; then
    pass "Panel layout includes ${APP_ID}"
else
    fail "${APP_ID} not in panel layout"
fi
if grep -q "plugin=org.kde.windowsmodern.icontasks" "$LAYOUT_FILE" 2>/dev/null; then
    fail "Layout still references the legacy ID org.kde.windowsmodern.icontasks — run ./dev.sh to migrate"
fi
if grep -q "plugin=metadata" "$LAYOUT_FILE" 2>/dev/null; then
    fail "Corrupted plugin=metadata entry in layout — will cause loading error"
else
    pass "No corrupted plugin=metadata"
fi

# 5. The .so is our fork (the fork registers the FloatingToolTipArea type)
if [ -f "$SO_PATH" ]; then
    if nm -DC "$SO_PATH" 2>/dev/null | grep -c "FloatingToolTipArea" >/dev/null; then
        pass "Plugin is the Windows Modern fork"
    else
        fail "Plugin at $SO_PATH is not the Windows Modern fork"
    fi
fi

# 6. It loads with the installed Qt and Plasma (an update can break that)
if [ -f "$SO_PATH" ]; then
    if problems="$(bash "$(dirname "$0")/../../../scripts/binary-loads.sh" "$SO_PATH")"; then
        pass "Plugin loads with the installed Qt and Plasma"
    else
        fail "Plugin does NOT load (Qt or Plasma was updated since it was built):"
        echo "       $(head -1 <<< "$problems")"
    fi
fi

# 7. The boot service that repeats step 3 after Plasma updates
if [ "$IN_HOME" = 0 ] && command -v systemctl &>/dev/null; then
    if systemctl is-enabled --quiet windows-modern-taskbar.service 2>/dev/null; then
        pass "Stays the taskbar after Plasma updates (windows-modern-taskbar.service)"
    else
        fail "windows-modern-taskbar.service is not enabled: the next Plasma update brings the stock taskbar back"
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

# 8. Recent errors (needs a running user session; reports 0 otherwise)
errors=$(journalctl --user -u plasma-plasmashell.service --since "1 minute ago" --no-pager 2>/dev/null \
    | grep -c "error.*${APP_ID}\|Cannot load.*${APP_ID}\|undefined symbol.*${APP_ID}" || true)
if [ "${errors:-0}" -eq 0 ]; then
    pass "No recent loading errors in plasmashell"
else
    fail "$errors recent loading errors in plasmashell"
fi

echo ""
if [ "$FAILED" -ne 0 ]; then
    echo "To fix issues: ./install.sh icontasks  (or: cd plasma/applets/org.kde.windowsmodern.icontasks && ./dev.sh)"
    exit 1
fi
echo "Icon Tasks OK."
