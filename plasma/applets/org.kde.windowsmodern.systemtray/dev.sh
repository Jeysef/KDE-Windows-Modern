#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  Windows Modern System Tray — dev cycle
#
#  The ONLY command to build and install this C++ applet.
#  Do NOT copy directories to ~/.local/share/plasma/plasmoids/
#  or /usr/share/plasma/plasmoids/ — that causes the dark rectangle.
#
#  Usage:  ./dev.sh
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$SRC_DIR/build"
APP_ID="org.kde.windowsmodern.systemtray"
LAYOUT_FILE="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"

BOLD="\033[1m"; GREEN="\033[32m"; YELLOW="\033[33m"; RED="\033[31m"; RESET="\033[0m"
info()  { echo -e "${GREEN}==>${RESET} ${BOLD}$*${RESET}"; }
warn()  { echo -e "${YELLOW}==>${RESET} $*"; }
err()   { echo -e "${RED}==>${RESET} $*"; }

# ── Detect install paths ───────────────────────────────────────────
detect_paths() {
    # Fedora lib64, Arch lib, Debian/Ubuntu lib/<multiarch> (issue #26).
    if ! QT_PLUGIN_DIR="$(bash "$SRC_DIR/../../../scripts/qt-plugin-dir.sh")"; then
        err "Cannot find the Qt 6 plugin directory (is Plasma 6 installed?)."
        exit 1
    fi
    PLUGIN_DST="$QT_PLUGIN_DIR/plasma/applets"
    KPACKAGE_DIR="/usr/share/plasma/plasmoids/${APP_ID}"
}

# ── Can it be installed at all? ───────────────────────────────────
# Image-based systems (Bazzite, Kinoite, SteamOS) have a read-only /usr:
# say so before a long build that could not be installed (#41).
detect_paths
if [[ ",$(findmnt -no OPTIONS -T "$PLUGIN_DST" 2>/dev/null)," == *,ro,* ]]; then
    err "$PLUGIN_DST is read-only."
    err "This looks like an image-based system (Bazzite, Kinoite, SteamOS...), where"
    err "compiled applets like this one cannot be added to /usr. The rest of Windows"
    err "Modern installs in your home folder and works without this applet."
    exit 1
fi

# ── Build ─────────────────────────────────────────────────────────
# WM_PREBUILT_SO: a prebuilt plugin (from a release) to install instead
# of building; set by scripts/install-*.sh when one matches this system.
if [ -n "${WM_PREBUILT_SO:-}" ]; then
    info "Using prebuilt plugin (no build needed)."
else
    info "Building..."
    bash "$SRC_DIR/../../../scripts/build-applet.sh" "$SRC_DIR" "$BUILD_DIR" "$BUILD_DIR/lib/plasma/applets/${APP_ID}.so"
fi

# ── Install .so only (no KPackage) ───────────────────────────────
# Installed while plasmashell still runs, so a cancelled password prompt
# leaves the session untouched.
info "Installing..."
PLUGIN_SRC="${WM_PREBUILT_SO:-$BUILD_DIR/lib/plasma/applets/${APP_ID}.so}"

# Paths go in as arguments to a quoted heredoc, so quotes, $ or backticks
# in them (e.g. in the checkout path) cannot change what root runs.
pkexec bash -s -- "$PLUGIN_DST" "$PLUGIN_SRC" "$KPACKAGE_DIR" <<'INSTALLEOF'
set -e
PLUGIN_DST="$1" PLUGIN_SRC="$2" KPACKAGE_DIR="$3"
mkdir -p "$PLUGIN_DST"
# install = new inode: a running plasmashell keeps its mapping of the
# old file instead of crashing on an in-place overwrite.
install -m 644 "$PLUGIN_SRC" "$PLUGIN_DST/"
command -v restorecon >/dev/null && restorecon "$PLUGIN_DST/$(basename "$PLUGIN_SRC")" || true
[ -n "$KPACKAGE_DIR" ] && rm -rf "$KPACKAGE_DIR"
echo "Installed."
INSTALLEOF

# ── Stop plasmashell (layout repairs need it stopped) ───────────
info "Stopping plasmashell..."
systemctl --user stop plasma-plasmashell.service 2>/dev/null || true
# Never leave the session without a shell if a later step fails. (On
# success the shell is started below, or by the batch driver.)
start_shell_on_failure() {
    local rc=$?
    if [ "$rc" -ne 0 ]; then
        systemctl --user start plasma-plasmashell.service 2>/dev/null || true
    fi
    exit "$rc"
}
trap start_shell_on_failure EXIT
sleep 1

# ── Fix layout if corrupted ───────────────────────────────────────
if grep -q "plugin=metadata" "$LAYOUT_FILE" 2>/dev/null; then
    info "Fixing corrupted plugin=metadata in layout..."
    sed -i "/\[Containments\]\[.*\]\[Applets\]/,/\[/s/^plugin=metadata$/plugin=${APP_ID}/" "$LAYOUT_FILE"
fi

# ── Existing panels with the stock tray get this one (issue #4) ──
# A panel made while the build failed (or before Windows Modern) keeps
# org.kde.plasma.systemtray forever. The tray is both an applet in the
# panel and a containment of its own; both carry this plugin= line, and
# the fork reads the same configuration, so position, child applets and
# hidden-icon settings stay. Edited while plasmashell is stopped: it
# keeps the file in memory and would write its own copy back.
if grep -q "^plugin=org\.kde\.plasma\.systemtray$" "$LAYOUT_FILE" 2>/dev/null; then
    info "Replacing the stock system tray in your panels..."
    sed -i "s/^plugin=org\.kde\.plasma\.systemtray$/plugin=${APP_ID}/" "$LAYOUT_FILE"
fi

# Also prune local copies (stale .so in ~/.local/lib* takes precedence over /usr)
rm -rf "$HOME/.local/share/plasma/plasmoids/${APP_ID}" 2>/dev/null || true
rm -f "$HOME/.local/lib64/qt6/plugins/plasma/applets/${APP_ID}.so" 2>/dev/null || true
rm -f "$HOME/.local/lib/qt6/plugins/plasma/applets/${APP_ID}.so" 2>/dev/null || true
info "Installed."

# ── Start plasmashell ────────────────────────────────────────────
# In batch mode (WM_BATCH=1) the parent 'all' driver restarts Plasma
# Shell once at the very end — skipping the start here avoids a storm
# of restarts when systray + icontasks install back-to-back.
if [ "${WM_BATCH:-0}" = "1" ]; then
    info "Installed (batch mode — Plasma Shell will restart at end of 'all')."
    exit 0
fi

info "Restarting plasmashell..."
systemctl --user start plasma-plasmashell.service
sleep 3

# ── Verify ───────────────────────────────────────────────────────
if [ -x "$SRC_DIR/verify.sh" ]; then
    info "Running health check..."
    bash "$SRC_DIR/verify.sh"
fi
