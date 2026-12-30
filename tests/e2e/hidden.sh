#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  hidden.sh — run a live test on a desktop nobody sees
#
#  A second KWin that draws to memory (1920×1080, on the GPU), with its
#  own home, D-Bus, runtime folder and plasmashell. Mouse and keyboard go
#  only to that KWin (tests/e2e/fakeinput.py), so you can keep working
#  while the test runs, and nothing you do can disturb it.
#
#  It runs this repository's code: the QML packages are linked, and the
#  compiled applets come from their build folders when those load (else
#  the installed ones), so nothing has to be installed first.
#
#  Usage: tests/e2e/hidden.sh COMMAND [ARGS...]
#    tests/e2e/hidden.sh tests/panel/e2e.py --out /tmp/shots clock
#    WM_HIDDEN_KEEP=1 …     keep the temp folder (home, log.txt)
#    WM_HOME_APPLETS=1 …    as on Bazzite: Plasma's own taskbar is there, ours
#                           is in the home folder (scripts/home-applets.sh)
#
#  Shared with the real session: the system bus (Wi-Fi, Bluetooth and
#  battery status) and sound. Tests must not switch those.
# ───────────────────────────────────────────────────────────────────
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# ── Outside: a transient unit, so that everything it starts is gone at the end ──
if [ "${1:-}" != --inside ]; then
    [ $# -gt 0 ] || { sed -n '3,21p' "$0"; exit 2; }
    tmp="$(mktemp -d /tmp/wm-hidden-XXXXXX)"     # short: socket paths have a length limit
    unit="wm-hidden-${tmp##*-}"
    # shellcheck disable=SC2317,SC2329  # called by the trap
    cleanup() {
        systemctl --user stop "$unit" 2>/dev/null || true
        if [ "${WM_HIDDEN_KEEP:-0}" = 1 ]; then echo "(kept: $tmp)"; else rm -rf "$tmp"; fi
    }
    trap cleanup EXIT
    trap 'exit 130' INT TERM
    status=0
    systemd-run --user --quiet --pipe --wait --collect --unit="$unit" --working-directory="$PWD" \
        --property=TimeoutStopSec=3 --setenv=PATH="$PATH" --setenv=WM_HIDDEN="$tmp" \
        --setenv=WM_HOME_APPLETS="${WM_HOME_APPLETS:-0}" \
        "$repo/tests/e2e/hidden.sh" --inside "$@" </dev/null & wait $! || status=$?
    exit "$status"
fi
shift

# ── Inside: a fresh home with Windows Modern ──
export HOME="$WM_HIDDEN/home" XDG_RUNTIME_DIR="$WM_HIDDEN/run"
real_run="/run/user/$(id -u)"
export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share"
export XDG_CACHE_HOME="$HOME/.cache" XDG_STATE_HOME="$HOME/.local/state"
export XDG_CONFIG_DIRS=/etc/xdg XDG_DATA_DIRS=/usr/local/share:/usr/share
export XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=KDE KDE_FULL_SESSION=true KDE_SESSION_VERSION=6
export QT_QPA_PLATFORM=wayland LANG=en_US.UTF-8 LANGUAGE=en_US
unset DISPLAY WAYLAND_DISPLAY SESSION_MANAGER DBUS_SESSION_BUS_ADDRESS "${!LC_@}"
# Input and screenshots without KWin's per-program permissions.
export KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1
# One log for the whole session instead of your journal (session.py reads it).
export QT_FORCE_STDERR_LOGGING=1
export QT_MESSAGE_PATTERN='%{time yyyy-MM-dd hh:mm:ss} %{appname}: %{if-category}%{category}: %{endif}%{message}'

data="$XDG_DATA_HOME"
mkdir -p "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME/Kvantum" "$HOME/Desktop" "$HOME/Documents" \
    "$data"/{plasma,kwin,color-schemes,aurorae,icons,wallpapers} \
    "$data"/plasma/{plasmoids,look-and-feel,desktoptheme,shells} "$data"/kwin/{tabbox,scripts} \
    "$WM_HIDDEN/plugins/plasma/applets"
chmod 700 "$XDG_RUNTIME_DIR"
[ ! -e "$real_run/pipewire-0" ] || ln -s "$real_run/pipewire-0" "$XDG_RUNTIME_DIR/"
export PULSE_SERVER="unix:$real_run/pulse/native"

for a in "$repo"/plasma/applets/*/; do
    a="${a%/}"
    if [ -f "$a/CMakeLists.txt" ]; then
        while read -r so; do
            if "$repo/scripts/binary-loads.sh" "$so" >/dev/null; then ln -sf "$so" "$WM_HIDDEN/plugins/plasma/applets/"; fi
        done < <(find "$a" -path "*/plasma/applets/*.so")
    else
        ln -s "$a" "$data/plasma/plasmoids/"
    fi
done
export QT_PLUGIN_PATH="$WM_HIDDEN/plugins"
if [ "${WM_HOME_APPLETS:-0}" = 1 ]; then
    stock=/var/lib/windows-modern/backup/plasmoids/org.kde.plasma.icontasks
    if [ ! -d /usr/share/plasma/plasmoids/org.kde.plasma.icontasks ]; then
        [ -d "$stock" ] || { echo "no stock taskbar package to test against"; exit 1; }
        mkdir -p "$WM_HIDDEN/stock/plasma/plasmoids"
        cp -r "$stock" "$WM_HIDDEN/stock/plasma/plasmoids/"
        export XDG_DATA_DIRS="$XDG_DATA_DIRS:$WM_HIDDEN/stock"
    fi
    for so in "$WM_HIDDEN"/plugins/plasma/applets/*.so; do
        id="$(basename "$so" .so)"
        "$repo/scripts/home-applets.sh" install "$id" "$so" "$repo/plasma/applets/org.kde.windowsmodern.${id##*.}/metadata.json"
    done
    export QT_PLUGIN_PATH="$data/windows-modern/plugins"
fi
ln -s "$repo"/plasma/look-and-feel/* "$data/plasma/look-and-feel/"
cp -r "$repo"/plasma/desktoptheme/* "$data/plasma/desktoptheme/"     # Plasma does not follow links here
ln -s "$repo"/plasma/windowswitcher/* "$data/kwin/tabbox/"
ln -s "$repo"/plasma/kwinscripts/* "$data/kwin/scripts/"
ln -s "$repo"/color-schemes/*.colors "$data/color-schemes/"
ln -s "$repo"/aurorae/* "$data/aurorae/"
mkdir -p "$data/aurorae/themes"; ln -s "$repo"/aurorae/* "$data/aurorae/themes/" 2>/dev/null || true
ln -s "$repo"/icons/* "$data/icons/"
ln -s "$repo"/wallpaper/* "$data/wallpapers/"
ln -s "$repo"/Kvantum/* "$XDG_CONFIG_HOME/Kvantum/"
printf '[General]\ntheme=Windows-modern\n' > "$XDG_CONFIG_HOME/Kvantum/kvantum.kvconfig"

cp "$repo/color-schemes/WindowsModernDark.colors" "$XDG_CONFIG_HOME/kdeglobals"
set_key() { kwriteconfig6 --file "$1" --group "$2" --key "$3" "$4"; }
set_key kdeglobals General ColorScheme WindowsModernDark
set_key kdeglobals Icons Theme windows-modern
set_key kdeglobals KDE widgetStyle kvantum-dark
set_key kdeglobals KDE LookAndFeelPackage org.kde.windowsmodern.dark
set_key plasmarc Theme name Windows-modern-dark
set_key plasma-welcomerc General LastSeenVersion 99.0.0
set_key kxkbrc Layout Use true                    # two layouts, so the tray shows them
set_key kxkbrc Layout LayoutList us,cz
set_key kwinrc TabBox LayoutName org.kde.windowsmodern.alttab
set_key kwinrc org.kde.kdecoration2 library org.kde.kwin.aurorae
set_key kwinrc org.kde.kdecoration2 theme __aurorae__svg__windows-modern-dark-aurorae
"$repo/scripts/install-sessionlock.sh" >/dev/null 2>&1      # only touches $HOME
for s in "$repo"/plasma/kwinscripts/*/; do set_key kwinrc Plugins "$(basename "$s")Enabled" true; done
set_key kwinrc Plugins minimizeallEnabled true
mkdir -p "$data/applications"
cp "$repo/config/applications/windowsmodern-screenshot.desktop" "$data/applications/"
# Nothing here may act for the real computer: KDE Connect would announce a
# second PC to your phone, the others would answer for its Bluetooth and Wi-Fi.
for m in bluedevil networkmanagement kdeconnect; do set_key kded6rc "Module-$m" autoload false; done
mkdir -p "$data/dbus-1/services"
for name in org.kde.kdeconnect org.bluez.obex org.kde.KSplash org.freedesktop.systemd1; do
    printf '[D-BUS Service]\nName=%s\nExec=/bin/false\n' "$name" > "$data/dbus-1/services/$name.service"
done

# ── KWin, plasmashell, then the command ──
export WAYLAND_DISPLAY=wm-hidden
cat > "$WM_HIDDEN/session.sh" <<'IN'
#!/bin/bash
exec 2>&3 3>&-
log="$WM_HIDDEN/log.txt"
env -u WAYLAND_DISPLAY kwin_wayland --virtual --width 1920 --height 1080 \
    --socket "$WAYLAND_DISPLAY" --no-lockscreen >> "$log" 2>&1 &
for _ in $(seq 100); do [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break; sleep 0.05; done
[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] || { echo "hidden KWin did not start:"; tail -20 "$log"; exit 1; }
dbus-update-activation-environment WAYLAND_DISPLAY 2>/dev/null
# Started by hand: Fedora's D-Bus service file for it does not run outside systemd.
for d in /usr/libexec /usr/lib/at-spi2-core /usr/lib; do
    [ -x "$d/at-spi-bus-launcher" ] || continue
    ATSPI_DBUS_IMPLEMENTATION=dbus-daemon "$d/at-spi-bus-launcher" --launch-immediately >> "$log" 2>&1 &
    break
done
for _ in $(seq 60); do busctl --user status org.a11y.Bus >/dev/null 2>&1 && break; sleep 0.05; done
for d in /usr/libexec /usr/lib/at-spi2-core /usr/lib; do
    [ ! -x "$d/at-spi2-registryd" ] || { "$d/at-spi2-registryd" >> "$log" 2>&1 & break; }
done
busctl --user set-property org.a11y.Bus /org/a11y/bus org.a11y.Status IsEnabled b true
panel() {
    plasmashell --no-respawn >> "$log" 2>&1 &
    shell=$!
    "$WM_REPO/tests/e2e/wait-panel.py" || { echo "the hidden panel did not appear:"; tail -20 "$log"; exit 1; }
}
panel
for group in shortcuts apps; do python3 "$WM_REPO/scripts/windows-shortcuts.py" apply --group $group >> "$log" 2>&1; done
if [[ "$*" == *tests/shortcuts/* ]]; then       # Win+A and Win+N are set while Plasma is stopped
    kill "$shell"; wait "$shell" 2>/dev/null
    python3 "$WM_REPO/scripts/windows-shortcuts.py" tray-apply >> "$log" 2>&1
    panel
fi
"$@"
IN
chmod +x "$WM_HIDDEN/session.sh"
export WM_REPO="$repo"
# dbus-daemon reports every service it starts on stderr: into the log with it,
# while the command keeps the real one.
exec 3>&2
exec dbus-run-session -- "$WM_HIDDEN/session.sh" "$@" 2>>"$WM_HIDDEN/log.txt"
