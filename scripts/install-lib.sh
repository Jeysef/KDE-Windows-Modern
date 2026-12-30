#!/bin/bash
# This is a library: its colors and *_DIR paths are used by the scripts that
# source it, so "assigned but unused" does not apply.
# shellcheck disable=SC2034
# ───────────────────────────────────────────────────────────────────
#  Shared library — sourced by all install-*.sh scripts
#
#  Provides install paths, logging, and reusable apply/reload helpers.
#  WM_BATCH=1 in the environment tells component scripts to install
#  files only — skip prompts, apply, and plasmashell restarts — because
#  the parent 'all' driver applies everything once at the end.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

# Always resolve to this file's own location so SRC_DIR is correct no
# matter which script sources us (install.sh, uninstall.sh, or a
# component script invoked directly).
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

BOLD="\033[1m"; GREEN="\033[32m"; BLUE="\033[34m"; YELLOW="\033[33m"; RED="\033[31m"; CYAN="\033[36m"; RESET="\033[0m"
info()  { echo -e "${GREEN}==>${RESET} ${BOLD}$*${RESET}"; }
warn()  { echo -e "${YELLOW}==>${RESET} $*"; }
err()   { echo -e "${RED}==>${RESET} $*"; }
step()  { echo -e "${CYAN}  >>${RESET} $*"; }

# ── Detect install target ──────────────────────────────────────────

if [ "$UID" -eq 0 ]; then
    AURORAE_DIR="/usr/share/aurorae/themes"
    SCHEMES_DIR="/usr/share/color-schemes"
    PLASMA_DIR="/usr/share/plasma/desktoptheme"
    LAYOUT_DIR="/usr/share/plasma/layout-templates"
    LOOKFEEL_DIR="/usr/share/plasma/look-and-feel"
    KVANTUM_DIR="/usr/share/Kvantum"
    WALLPAPER_DIR="/usr/share/wallpapers"
    ICONS_DIR="/usr/share/icons"
    APPLETS_DIR="/usr/share/plasma/plasmoids"
    TABBOX_DIR="/usr/share/kwin/tabbox"
else
    AURORAE_DIR="$HOME/.local/share/aurorae/themes"
    SCHEMES_DIR="$HOME/.local/share/color-schemes"
    PLASMA_DIR="$HOME/.local/share/plasma/desktoptheme"
    LAYOUT_DIR="$HOME/.local/share/plasma/layout-templates"
    LOOKFEEL_DIR="$HOME/.local/share/plasma/look-and-feel"
    KVANTUM_DIR="$HOME/.config/Kvantum"
    WALLPAPER_DIR="$HOME/.local/share/wallpapers"
    ICONS_DIR="$HOME/.local/share/icons"
    APPLETS_DIR="$HOME/.local/share/plasma/plasmoids"
    TABBOX_DIR="$HOME/.local/share/kwin/tabbox"
fi

ensure_dir() {
    mkdir -p "$1" 2>/dev/null || { err "Cannot create $1 — try running as root (sudo)"; exit 1; }
}

# ── Reusable helpers ───────────────────────────────────────────────

# True when running on a terminal (safe to prompt).
is_interactive() { [ -t 0 ]; }

# True when the parent 'all' driver is in charge — component scripts
# should then install files only and stay silent.
is_batch() { [ "${WM_BATCH:-0}" = "1" ]; }

# Wait up to ~5 s for the plasmashell process to disappear.
_wait_plasmashell_exit() {
    local i
    for i in {1..25}; do
        pgrep -x plasmashell >/dev/null 2>&1 || return 0
        sleep 0.2
    done
    return 1
}

# Return the name of the available KDE launcher (kstart6 or kstart).
_kstart_cmd() {
    if command -v kstart6 &>/dev/null; then
        echo "kstart6"
    elif command -v kstart &>/dev/null; then
        echo "kstart"
    else
        echo ""
    fi
}

# Restart Plasma Shell for the running user session (no-op if not running).
restart_plasmashell() {
    # Only when running inside a graphical session (never from a TTY or root).
    [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || return 0
    if command -v systemctl &>/dev/null && systemctl --user cat plasma-plasmashell.service &>/dev/null; then
        # restart also *starts* the shell when it is stopped — the C++ applet
        # installers stop it in batch mode and leave the start to us.
        info "Restarting Plasma Shell..."
        systemctl --user restart plasma-plasmashell.service
        return 0
    fi
    if ! pgrep -x plasmashell >/dev/null 2>&1; then
        info "Starting Plasma Shell..."
        local kstart
        kstart="$(_kstart_cmd)"
        if [ -n "$kstart" ]; then $kstart plasmashell >/dev/null 2>&1; else (setsid plasmashell >/dev/null 2>&1 &); fi
        return 0
    fi
    info "Restarting Plasma Shell..."

    # Graceful quit first, fall back to killall.
    if command -v kquitapp6 &>/dev/null; then
        kquitapp6 plasmashell 2>/dev/null || true
    else
        killall plasmashell 2>/dev/null || true
    fi

    if ! _wait_plasmashell_exit; then
        warn "Plasma Shell did not stop gracefully; forcing..."
        killall -9 plasmashell 2>/dev/null || true
        sleep 0.5
    fi

    # Let the session bus release the old plasma-shell name before restarting.
    sleep 0.5

    local kstart
    kstart="$(_kstart_cmd)"
    if [ -n "$kstart" ]; then
        $kstart plasmashell >/dev/null 2>&1
    else
        warn "kstart not found; launching plasmashell directly..."
        plasmashell >/dev/null 2>&1 &
    fi

    # Verify the shell actually came back; retry once if it didn't.
    sleep 1
    if ! pgrep -x plasmashell >/dev/null 2>&1; then
        warn "Plasma Shell did not restart; trying once more..."
        if [ -n "$kstart" ]; then
            $kstart plasmashell >/dev/null 2>&1
        else
            plasmashell >/dev/null 2>&1 &
        fi
        sleep 2
    fi

    if ! pgrep -x plasmashell >/dev/null 2>&1; then
        err "Plasma Shell could not be restarted."
        err "Run manually:  killall plasmashell && kstart plasmashell"
        return 1
    fi

    # Give the layout script time to finish rebuilding panels before we return.
    sleep 1
}

# ── Cursor theme ──────────────────────────────────────────────────
# Win10OS cursors (yeyushengfan258, GPL-3.0: the author's own drawings in
# the Windows 10 style). Fetched from upstream at a pinned commit, never
# bundled; skipped when the theme is already installed anywhere.
CURSOR_THEME="Win10OS-cursors"
CURSOR_URL="https://github.com/yeyushengfan258/Win10OS-cursors/archive/79d13bb90eb9346a40a2da5a1f5cb24cb919f256.tar.gz"
CURSOR_SHA256="c2babe0b2ad4db74052dd724b22f0b5fa5fc6ac0a1181bf686f2c6beffebd393"

cursor_theme_installed() {
    local d
    for d in "$HOME/.local/share/icons" "$HOME/.icons" /usr/share/icons /usr/local/share/icons; do
        [ -f "$d/$CURSOR_THEME/index.theme" ] && return 0
    done
    return 1
}

# download <url> <file>, in up to four tries. Returns 2 when the file does
# not exist there, 1 when the connection failed.
download() {
    local url="$1" dest="$2" code try
    for try in 1 2 3 4; do
        code="$(curl -sfL --connect-timeout 15 --speed-limit 1000 --speed-time 20 \
            -o "$dest" -w '%{http_code}' "$url" 2>/dev/null)" && return 0
        case "$code:$url" in 404:*|*:file://*) return 2 ;; esac
        [ "$try" -eq 4 ] || sleep "$try"
    done
    return 1
}

install_cursor_theme() {
    cursor_theme_installed && return 0
    [ "$UID" -ne 0 ] || return 0
    step "Cursor theme: fetching $CURSOR_THEME (GPL-3.0)"
    local tmp dst="$HOME/.local/share/icons/$CURSOR_THEME"
    tmp="$(mktemp -d)"
    if download "$CURSOR_URL" "$tmp/c.tar.gz" \
       && echo "$CURSOR_SHA256  $tmp/c.tar.gz" | sha256sum -c --status \
       && tar -xzf "$tmp/c.tar.gz" -C "$tmp" --wildcards '*/dist/*'; then
        ensure_dir "$dst"
        cp -a "$tmp"/*/dist/. "$dst/"
        ensure_dir "$HOME/.local/share/windows-modern/backup"
        touch "$HOME/.local/share/windows-modern/backup/cursor-theme.ours"
    else
        warn "Could not fetch the $CURSOR_THEME cursors; the cursor falls back to the system one."
    fi
    rm -rf "$tmp"
}

# ── Prebuilt C++ plugins ───────────────────────────────────────────
# Releases carry the System Tray and Icon Tasks plugins built per distro,
# Plasma and Qt version (scripts/package-plugins.sh, CI). A plugin only
# works with the exact versions it was built against, and only matches the
# source when this checkout *is* that release, so both are checked; in any
# other case the applets are built from source.
#
# Testing: WM_PREBUILT_URL=<URL of a folder with the assets, file:// works>
# uses those assets whatever the checkout is.
PREBUILT_REPO_URL="https://github.com/Jeysef/KDE-Windows-Modern/releases/download"

# e.g. fedora45-plasma6.8.2-qt6.11.2-x86_64; empty when unknown.
plugin_platform_key() {
    command -v rpm &>/dev/null || return 0
    local id ver plasma qt
    # Bazzite and other Fedora derivatives ship Fedora's Plasma and Qt.
    id="$(. /etc/os-release && case " ${ID_LIKE:-} " in *" fedora "*) echo fedora ;; *) echo "${ID:-}" ;; esac)"; ver="$(. /etc/os-release && echo "${VERSION_ID:-}")"
    plasma="$(rpm -q --qf '%{VERSION}' plasma-workspace-libs 2>/dev/null)" || return 0
    qt="$(rpm -q --qf '%{VERSION}' qt6-qtbase 2>/dev/null)" || return 0
    [ -n "$id" ] && [ -n "$ver" ] && echo "${id}${ver}-plasma${plasma}-qt${qt}-$(uname -m)"
}

# The release tag this checkout is exactly (vX.Y.Z), or empty.
release_tag() {
    if [ -d "$SRC_DIR/.git" ]; then
        # Local changes to the plugins' source: not the release's build.
        if [ -n "$(git -C "$SRC_DIR" status --porcelain --untracked-files=no -- plasma/applets 2>/dev/null)" ]; then
            return 0
        fi
        git -C "$SRC_DIR" describe --exact-match --tags HEAD 2>/dev/null || true
    elif command -v python3 &>/dev/null; then
        # A release tarball (no git): its version is the applets' Version.
        python3 -c 'import json,sys; print("v" + json.load(open(sys.argv[1]))["KPlugin"]["Version"])' \
            "$SRC_DIR/plasma/applets/org.kde.windowsmodern.systemtray/metadata.json" 2>/dev/null || true
    fi
}

# True when this checkout's release has plugins for this system.
prebuilt_available() {
    local key tag base
    key="$(plugin_platform_key)"; [ -n "$key" ] || return 1
    if [ -n "${WM_PREBUILT_URL:-}" ]; then
        base="$WM_PREBUILT_URL"
    else
        tag="$(release_tag)"; [ -n "$tag" ] || return 1
        base="$PREBUILT_REPO_URL/$tag"
    fi
    local sums; sums="$(mktemp)"
    download "$base/SHA256SUMS" "$sums" || true
    if grep -qF " windows-modern-plugins-${key}.tar.gz" "$sums"; then rm -f "$sums"; return 0; fi
    rm -f "$sums"; return 1
}

# After a failed build: the ways that need no compiler, or how to get one.
prebuilt_hint() {
    local key; key="$(plugin_platform_key)"
    if [[ "$key" == fedora* ]] && [ -z "$(release_tag)" ]; then
        warn "Releases bring it ready-made for current Fedora systems (Bazzite and Kinoite"
        warn "too), so no compiler is needed: use the zip of the latest release."
        warn "https://github.com/Jeysef/KDE-Windows-Modern/releases/latest"
    else
        warn "Build packages: see the README (System Tray section)."
    fi
}

# fetch_prebuilt_plugin <applet-id> <dest.so>: download this platform's
# build, check it against the release's SHA256SUMS and extract <applet-id>.so.
# Returns non-zero (quietly) when there is no usable prebuilt plugin.
fetch_prebuilt_plugin() {
    local applet="$1" dest="$2" key tag base file tmp rc=0
    key="$(plugin_platform_key)"; [ -n "$key" ] || return 1
    if [ -n "${WM_PREBUILT_URL:-}" ]; then
        base="$WM_PREBUILT_URL"
    else
        tag="$(release_tag)"
        [ -n "$tag" ] || return 1
        base="$PREBUILT_REPO_URL/$tag"
    fi
    file="windows-modern-plugins-${key}.tar.gz"
    tmp="$(mktemp -d)"
    { download "$base/$file" "$tmp/$file" && download "$base/SHA256SUMS" "$tmp/SHA256SUMS"; } || rc=$?
    if [ "$rc" -ne 0 ]; then
        [ "$rc" -eq 2 ] || warn "Could not download the ready-made plugin (connection problem). Run this again to retry; building it here instead."
        rm -rf "$tmp"; return 1
    fi
    if ! (cd "$tmp" && grep -F " $file" SHA256SUMS | sha256sum -c --status); then
        warn "Prebuilt $file does not match its checksum — building from source instead."
        rm -rf "$tmp"; return 1
    fi
    if ! tar -xzf "$tmp/$file" -C "$tmp" "$applet.so" 2>/dev/null \
       && ! tar -xzf "$tmp/$file" -C "$tmp" "./$applet.so" 2>/dev/null; then
        rm -rf "$tmp"; return 1
    fi
    if ! "$SRC_DIR/scripts/binary-loads.sh" "$tmp/$applet.so" >/dev/null; then
        warn "The prebuilt plugin does not load on this system — building from source instead."
        rm -rf "$tmp"; return 1
    fi
    mkdir -p "$(dirname "$dest")"
    mv "$tmp/$applet.so" "$dest"
    rm -rf "$tmp"
    step "Using the prebuilt plugin for $key"
}

# Stop Plasma Shell (for config it rewrites on exit). restart_plasmashell
# starts it again.
stop_plasmashell() {
    if command -v systemctl &>/dev/null && systemctl --user cat plasma-plasmashell.service &>/dev/null; then
        systemctl --user stop plasma-plasmashell.service
    elif command -v kquitapp6 &>/dev/null; then
        kquitapp6 plasmashell 2>/dev/null || true
    fi
    _wait_plasmashell_exit || killall plasmashell 2>/dev/null || true
}

# Install distro packages that are missing, with one password prompt.
# Usage: install_packages <package>...   (same names on Fedora/Debian/Arch/openSUSE)
install_packages() {
    local missing=() p
    for p in "$@"; do
        if command -v rpm &>/dev/null && rpm -q "$p" &>/dev/null; then continue; fi
        if command -v dpkg-query &>/dev/null && grep -q "ok installed" <<< "$(dpkg-query -W -f='${Status}' "$p" 2>/dev/null)"; then continue; fi
        if command -v pacman &>/dev/null && pacman -Q "$p" &>/dev/null; then continue; fi
        missing+=("$p")
    done
    [ "${#missing[@]}" -eq 0 ] && { step "Already installed: $*"; return 0; }
    local cmd
    # Image-based systems: a package becomes part of the system image and needs
    # a restart, so that is left to you.
    if [ -e /run/ostree-booted ]; then
        warn "Missing: ${missing[*]}"
        warn "To add them:  rpm-ostree install ${missing[*]}   then restart the computer."
        return 1
    fi
    # zypper first: openSUSE can have dnf installed too.
    if command -v zypper &>/dev/null; then cmd="zypper --non-interactive install"
    elif command -v dnf &>/dev/null; then cmd="dnf install -y --skip-unavailable"
    elif command -v apt-get &>/dev/null; then cmd="apt-get install -y"
    elif command -v pacman &>/dev/null; then cmd="pacman -S --needed --noconfirm"
    else
        warn "No supported package manager; install yourself: ${missing[*]}"
        return 1
    fi
    step "Installing ${missing[*]} (password prompt)..."
    # shellcheck disable=SC2086  # $cmd is a command line on purpose
    pkexec $cmd "${missing[@]}"
}

# Start Plasma Shell if it is stopped, and wait until it takes requests. The
# C++ applets' installers leave it stopped in batch mode, and a layout or
# wallpaper sent to a stopped shell is lost without an error.
ensure_plasmashell() {
    [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || return 0
    command -v busctl &>/dev/null || return 0
    if ! pgrep -u "$UID" -x plasmashell >/dev/null 2>&1; then restart_plasmashell; fi
    local i
    for i in {1..50}; do
        # Its desktops exist: it has finished loading.
        if grep -q '[1-9]' <<< "$(busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell \
                evaluateScript s 'print(desktops().length)' 2>/dev/null)"; then return 0; fi
        sleep 0.2
    done
    warn "Plasma Shell does not answer; the panel layout and wallpaper may not be applied."
}

# Apply a global theme. Usage: apply_lookandfeel <theme-id> [reset]
# 'reset' adds --resetLayout so the desktop layout is rebuilt from the theme.
apply_lookandfeel() {
    local id="$1"
    local reset_flag=""
    [ "${2:-}" = "reset" ] && reset_flag="--resetLayout"
    if [ "$UID" -eq 0 ]; then
        warn "Running as root — apply the theme manually from a user session."
        return 0
    fi
    if ! command -v plasma-apply-lookandfeel &>/dev/null; then
        warn "plasma-apply-lookandfeel not found — apply manually in System Settings."
        return 0
    fi
    ensure_plasmashell
    info "Applying $id ${reset_flag:+with layout reset}..."
    plasma-apply-lookandfeel -a "$id" $reset_flag
    # No splash screen. A global theme cannot ask for that: applying one
    # always writes Engine=KSplashQML and clears the user's ksplashrc, and
    # startplasma looks only at Engine (Theme=None then shows Breeze's).
    if command -v kwriteconfig6 &>/dev/null; then
        kwriteconfig6 --file ksplashrc --group KSplash --key Engine none
        kwriteconfig6 --file ksplashrc --group KSplash --key Theme None
    fi
    bash "$SRC_DIR/scripts/set-wallpaper.sh" || true
}

# Set the Application Style (widgetStyle) so Kvantum actually renders.
# Variant 'dark' uses kvantum-dark, 'light' uses kvantum.
apply_kvantum_engine() {
    local variant="${1:-dark}"
    if [ "$UID" -eq 0 ]; then return 0; fi
    command -v kwriteconfig6 &>/dev/null || return 0
    local style="kvantum"
    [ "$variant" = "dark" ] && style="kvantum-dark"
    # Without Kvantum, Qt would fall back to its own bare style.
    if [ ! -e "$(bash "$SRC_DIR/scripts/qt-plugin-dir.sh")/styles/libkvantum.so" ]; then
        warn "Kvantum is not installed: applications keep the Breeze style. Install it, then"
        warn "run ./install.sh lookfeel."
        style="Breeze"
    fi
    step "Setting Application Style → $style"
    kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle "$style"
}

# Ask the running KWin to reload kwinrc. dbus-send defaults to sending a
# *signal*, which KWin ignores, so --type=method_call is required.
# Transparency effects (install-transparency.sh): this file exists while
# they are off, holding the blur setting to restore.
TRANSPARENCY_OFF_FILE="$HOME/.local/share/windows-modern/transparency-off"

# Kvantum's see-through windows and blur, in every installed Windows Modern
# Kvantum theme (dark and light): kvantum_transparency true|false.
# transparent_dolphin_view/pcmanfm_* make the file managers see-through.
kvantum_transparency() {
    local value="$1" f
    for f in "$KVANTUM_DIR"/Windows-modern/*.kvconfig; do
        [ -f "$f" ] || continue
        sed -i -E "s/^(translucent_windows|blurring|popup_blurring|blur_translucent|transparent_dolphin_view|transparent_pcmanfm_sidepane|transparent_pcmanfm_view)=.*/\1=${value}/" "$f"
    done
}

kwin_reconfigure() {
    command -v dbus-send &>/dev/null || return 0
    dbus-send --session --type=method_call --dest=org.kde.KWin /KWin org.kde.KWin.reconfigure \
        2>/dev/null || warn "Could not reach KWin — changes apply at next login."
}

# Window animations: KDE's defaults already match Windows 11 (scale on
# open/close, squash into the taskbar on minimize, maximize, slide between
# desktops). Except Show Desktop: KDE slides every window to the screen
# corners (windowaperture); Windows just gets them out of the way. Turned
# off only if the user never set it.
post_kwin_effects() {
    command -v kreadconfig6 &>/dev/null || return 0
    if [ -z "$(kreadconfig6 --file kwinrc --group Plugins --key windowapertureEnabled)" ]; then
        kwriteconfig6 --file kwinrc --group Plugins --key windowapertureEnabled false
        kwin_reconfigure
    fi
}

# KWin tiny borders + reconfigure (the "post_install" borders step).
post_kwin_borders() {
    command -v kwriteconfig6 &>/dev/null || return 0
    step "KWin border size → Tiny"
    kwriteconfig6 --file kwinrc --group "org.kde.kdecoration2" --key "BorderSize" "Tiny"
    kwriteconfig6 --file kwinrc --group "org.kde.kdecoration2" --key "BorderSizeAuto" "false"
    kwin_reconfigure
}

# KWin Alt+Tab lists windows from every monitor, like Windows 11.
# [TabBox] MultiScreenMode: 0 = all monitors (default), 1 = current only,
# 2 = exclude current.
post_kwin_alt_tab_all_monitors() {
    command -v kwriteconfig6 &>/dev/null || return 0
    step "KWin Alt+Tab → all monitors"
    kwriteconfig6 --file kwinrc --group "TabBox" --key "MultiScreenMode" "0"
    kwin_reconfigure
}

# KWin Alt+Tab: use the Windows Modern window switcher.
ALT_TAB_LAYOUT="org.kde.windowsmodern.alttab"
post_kwin_alt_tab_switcher() {
    command -v kwriteconfig6 &>/dev/null || return 0
    [ -d "$TABBOX_DIR/$ALT_TAB_LAYOUT" ] || return 0
    step "KWin Alt+Tab → Windows Modern switcher"
    kwriteconfig6 --file kwinrc --group "TabBox" --key "LayoutName" "$ALT_TAB_LAYOUT"
    kwin_reconfigure
}

# Prompt the user for a theme variant. Prints 'light' or 'dark'.
# Non-interactive sessions default to dark (no prompt).
# Prompt text goes to stderr so callers can safely use command substitution
# to capture only the answer (e.g. variant="$(ask_theme_variant)").
ask_theme_variant() {
    if ! is_interactive; then
        echo "dark"
        return
    fi
    echo "" >&2
    echo -e "${BOLD}┌──────────────────────────────────────────────────────┐${RESET}" >&2
    echo -e "${BOLD}│  Choose the Windows Modern theme variant             │${RESET}" >&2
    echo -e "${BOLD}└──────────────────────────────────────────────────────┘${RESET}" >&2
    echo "" >&2
    echo -e "  ${BOLD}1${RESET}) Light  (org.kde.windowsmodern.light)" >&2
    echo -e "  ${BOLD}2${RESET}) Dark   (org.kde.windowsmodern.dark)" >&2
    echo "" >&2
    echo -e "  Type ${BOLD}1${RESET} for Light, ${BOLD}2${RESET} for Dark, or press ${BOLD}Enter${RESET} for Dark." >&2
    echo "" >&2
    read -r -p "  Choice [2]: " choice
    choice="${choice:-2}"
    case "$choice" in
        1|light|Light) echo "light" ;;
        *) echo "dark" ;;
    esac
}

# ── Start menu layout (Windows 11 or Classic) ──────────────────────
# Stored per Start button in Plasma's applet config (menuLayout: 1 Windows
# 11, 0 Classic; the applet's default is 1).
STARTMENU_ID="org.kde.windowsmodern.startmenu"
APPLETSRC_NAME="plasma-org.kde.plasma.desktop-appletsrc"

# "containment applet" for every Start button on the user's panels.
startmenu_applets() {
    local rc="${XDG_CONFIG_HOME:-$HOME/.config}/$APPLETSRC_NAME"
    [ -f "$rc" ] || return 0
    awk -v id="$STARTMENU_ID" '
        /^\[/ { group = $0 }
        $0 == "plugin=" id && group ~ /^\[Containments\]\[[0-9]+\]\[Applets\]\[[0-9]+\]$/ {
            gsub(/\[|\]/, " ", group); split(group, p, " +"); print p[3], p[5]
        }' "$rc"
}

# A Start button's layout as stored ("" when never chosen: the default).
_startmenu_layout_of() {
    kreadconfig6 --file "$APPLETSRC_NAME" --group Containments --group "$1" --group Applets \
        --group "$2" --group Configuration --group General --key menuLayout 2>/dev/null
}

# The layout to preselect: the first Start button's choice, else Windows 11.
current_startmenu_layout() {
    local c a v
    while read -r c a; do
        [ -n "$c" ] || continue
        v="$(_startmenu_layout_of "$c" "$a")"
        if [ -n "$v" ]; then echo "$v"; return; fi
    done <<< "$(startmenu_applets)"
    echo 1
}

# Ask for the Start menu layout. Prints 1 (Windows 11) or 0 (Classic).
# WM_STARTMENU_LAYOUT=windows11|classic answers it; non-interactive runs
# keep the current choice. Prompt text goes to stderr (see ask_theme_variant).
ask_startmenu_layout() {
    case "${WM_STARTMENU_LAYOUT:-}" in
        classic|0)   echo 0; return ;;
        windows11|1) echo 1; return ;;
    esac
    local current; current="$(current_startmenu_layout)"
    if ! is_interactive; then
        echo "$current"
        return
    fi
    local def=1; [ "$current" = "0" ] && def=2
    echo "" >&2
    echo -e "${BOLD}┌──────────────────────────────────────────────────────┐${RESET}" >&2
    echo -e "${BOLD}│  Choose the Start menu layout                        │${RESET}" >&2
    echo -e "${BOLD}└──────────────────────────────────────────────────────┘${RESET}" >&2
    echo "" >&2
    echo -e "  ${BOLD}1${RESET}) Windows 11  (search on top, pinned grid, footer with power)" >&2
    echo -e "  ${BOLD}2${RESET}) Classic     (pinned list and places column, Shut down below)" >&2
    echo "" >&2
    echo -e "  Press ${BOLD}Enter${RESET} for ${BOLD}${def}${RESET}. Change it any time: right-click Start → Configure → Layout." >&2
    echo "" >&2
    local choice
    read -r -p "  Choice [${def}]: " choice
    case "${choice:-$def}" in
        2|classic|Classic) echo 0 ;;
        *) echo 1 ;;
    esac
}

# Set every Start button's layout (1 or 0). Plasma keeps its config in
# memory, so it is stopped first, only when something changes; the caller
# restarts it (restart_plasmashell also starts a stopped shell).
apply_startmenu_layout() {
    local want="$1" c a v changes=()
    while read -r c a; do
        [ -n "$c" ] || continue
        v="$(_startmenu_layout_of "$c" "$a")"
        [ "${v:-1}" = "$want" ] || changes+=("$c $a")
    done <<< "$(startmenu_applets)"
    [ "${#changes[@]}" -gt 0 ] || return 0
    step "Start menu layout → $([ "$want" = 1 ] && echo "Windows 11" || echo "Classic")"
    pgrep -x plasmashell >/dev/null 2>&1 && stop_plasmashell
    local pair
    for pair in "${changes[@]}"; do
        read -r c a <<< "$pair"
        kwriteconfig6 --file "$APPLETSRC_NAME" --group Containments --group "$c" --group Applets \
            --group "$a" --group Configuration --group General --key menuLayout "$want"
    done
}

# Map a variant name to the look-and-feel package id.
lookfeel_id() {
    case "$1" in
        light) echo "org.kde.windowsmodern.light" ;;
        *)     echo "org.kde.windowsmodern.dark" ;;
    esac
}
