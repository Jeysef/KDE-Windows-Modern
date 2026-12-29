#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  install-startmenu.sh — Start Menu applet (pure QML)
# ───────────────────────────────────────────────────────────────────
# shellcheck source=scripts/install-lib.sh
source "$(dirname "$0")/install-lib.sh"

src="$SRC_DIR/plasma/applets/org.kde.windowsmodern.startmenu"
[ -d "$src" ] || { warn "Start Menu not found — skipping."; exit 0; }

info "Installing Start Menu applet..."

# Prefer kpackagetool6 so Plasma registers and can hot-reload the package.
if command -v kpackagetool6 &>/dev/null; then
    if grep -q "org.kde.windowsmodern.startmenu" <<< "$(kpackagetool6 --list --type Plasma/Applet 2>/dev/null)"; then
        step "Upgrading existing package"
        kpackagetool6 --upgrade "$src" --type Plasma/Applet
    else
        step "Installing new package"
        kpackagetool6 --install "$src" --type Plasma/Applet
    fi
else
    warn "kpackagetool6 not found — falling back to manual copy."
    ensure_dir "$APPLETS_DIR"
    rm -rf "$APPLETS_DIR/org.kde.windowsmodern.startmenu"
    cp -r "$src" "$APPLETS_DIR/"
fi

info "Start Menu installed."

# The layout (Windows 11 or Classic) of the Start buttons on the panels.
# The 'all' driver asks up front and applies it after rebuilding the panel
# (WM_STARTMENU_DEFER); with no Start button yet there is nothing to set.
shell_stopped_here=0
# Only when someone answers (a person, or WM_STARTMENU_LAYOUT): a plain
# reinstall leaves every Start button as it is.
if [ "${WM_STARTMENU_DEFER:-0}" != 1 ] && [ -n "$(startmenu_applets)" ] \
   && { is_interactive || [ -n "${WM_STARTMENU_LAYOUT:-}" ]; }; then
    was_running=0
    pgrep -x plasmashell >/dev/null 2>&1 && was_running=1
    apply_startmenu_layout "$(ask_startmenu_layout)"
    if [ "$was_running" = 1 ] && ! pgrep -x plasmashell >/dev/null 2>&1; then
        shell_stopped_here=1
    fi
fi

# Plasma Shell must be restarted for the updated applet to be reloaded in
# the running session. In batch mode the parent 'all' driver restarts
# once at the end; standalone we restart now (no prompt).
if is_batch; then
    exit 0
fi

if [ "$shell_stopped_here" = 0 ] && ! pgrep -x plasmashell >/dev/null 2>&1; then
    warn "Plasma Shell not running — Start Menu will load on next session."
    exit 0
fi

if ! is_interactive; then
    info "Non-interactive install — restarting Plasma Shell to apply."
    restart_plasmashell
    exit 0
fi

restart_plasmashell
