#!/bin/bash
# ───────────────────────────────────────────────────────────────────
#  home-applets.sh — the compiled applets, installed in the home folder
#
#  Image-based systems (Bazzite, Kinoite, SteamOS…) have a read-only /usr,
#  so the System Tray and Icon Tasks cannot go where Plasma looks for
#  compiled applets (issue #41). Instead:
#    ~/.local/share/windows-modern/plugins/plasma/applets/<id>.so
#    plasmashell gets that folder through QT_PLUGIN_PATH (a systemd drop-in)
#
#  Icon Tasks reuses the ID of Plasma's own taskbar, whose package in /usr
#  cannot be moved aside here. A package with that ID in the home folder is
#  found first. It has to be complete, or Plasma goes on to the one in /usr;
#  its main.qml is never shown, because the plugin brings its own QML.
#
#  A system update can leave the plugin unable to load. The drop-in runs
#  "check" before each start of plasmashell, which then takes our package
#  away, so that you get Plasma's taskbar instead of none.
#
#  Usage:  scripts/home-applets.sh needed                       exit 0: use the home folder
#          scripts/home-applets.sh install <id> <so> <metadata.json>
#          scripts/home-applets.sh remove <id>
#          scripts/home-applets.sh path <id>                    print where its .so goes
#          scripts/home-applets.sh check
#  WM_HOME_APPLETS=1 uses the home folder on any system (0: never).
# ───────────────────────────────────────────────────────────────────
set -euo pipefail

BASE="$HOME/.local/share/windows-modern"
PLUGINS="$BASE/plugins"
APPLETS="$PLUGINS/plasma/applets"
TASKBAR=org.kde.plasma.icontasks
PACKAGE="$BASE/taskbar-package"
PACKAGE_LINK="$HOME/.local/share/plasma/plasmoids/$TASKBAR"
DROPIN="$HOME/.config/systemd/user/plasma-plasmashell.service.d/windows-modern.conf"

reload_units() { systemctl --user daemon-reload 2>/dev/null || true; }

# Only ever touches our own link, never a package somebody else put there.
unlink_package() { [ ! -L "$PACKAGE_LINK" ] || rm -f "$PACKAGE_LINK"; }

check() {
    local so="$APPLETS/$TASKBAR.so"
    if [ -f "$so" ] && [ -d "$PACKAGE" ] && ! grep -qE 'not found|undefined symbol' <<< "$(ldd -r "$so" 2>&1)"; then
        mkdir -p "$(dirname "$PACKAGE_LINK")"
        [ -e "$PACKAGE_LINK" ] && [ ! -L "$PACKAGE_LINK" ] || ln -sfn "$PACKAGE" "$PACKAGE_LINK"
    else
        unlink_package
    fi
}

case "${1:-}" in
    needed)
        case "${WM_HOME_APPLETS:-}" in 1) exit 0 ;; 0) exit 1 ;; esac
        # ostree: /usr may be unlocked for now, but the next boot undoes that.
        [ ! -e /run/ostree-booted ] || exit 0
        [[ ",$(findmnt -no OPTIONS -T /usr 2>/dev/null)," == *,ro,* ]]
        ;;
    path)
        echo "$APPLETS/${2:?applet id}.so"
        ;;
    install)
        id="${2:?applet id}" so="${3:?plugin}" metadata="${4:?metadata.json}"
        # install = new inode: a running plasmashell keeps the old file.
        install -D -m 644 "$so" "$APPLETS/$id.so"
        if [ "$id" = "$TASKBAR" ]; then
            mkdir -p "$PACKAGE/contents/ui"
            sed "s|\"KPlugin\": {|&\n        \"Id\": \"$TASKBAR\",|" "$metadata" > "$PACKAGE/metadata.json"
            printf 'import QtQuick\n\n// Never shown: the plugin has its own QML (home-applets.sh).\nItem {}\n' \
                > "$PACKAGE/contents/ui/main.qml"
            [ ! -d "$PACKAGE_LINK" ] || [ -L "$PACKAGE_LINK" ] || rm -rf "$PACKAGE_LINK"
        fi
        # The checkout may be deleted later, so the login check uses a copy.
        [ "$0" -ef "$BASE/home-applets.sh" ] || install -m 755 "$0" "$BASE/home-applets.sh"
        mkdir -p "$(dirname "$DROPIN")"
        # Environment= replaces the session's value, so keep what was there.
        others="$(systemctl --user show-environment 2>/dev/null | sed -n 's/^QT_PLUGIN_PATH=//p' || true)"
        case ":$others:" in *":$PLUGINS:"*) others="" ;; esac
        cat > "$DROPIN" <<EOF
# Windows Modern: compiled applets from the home folder (scripts/home-applets.sh)
[Service]
Environment="QT_PLUGIN_PATH=$PLUGINS${others:+:$others}"
ExecStartPre=-/bin/bash "$BASE/home-applets.sh" check
EOF
        check
        reload_units
        ;;
    remove)
        id="${2:?applet id}"
        rm -f "$APPLETS/$id.so"
        if [ "$id" = "$TASKBAR" ]; then unlink_package; rm -rf "$PACKAGE"; fi
        # The last one: nothing left to load.
        if [ -z "$(find "$APPLETS" -name '*.so' 2>/dev/null)" ]; then
            rm -rf "$PLUGINS"
            if [ -f "$DROPIN" ]; then rm -f "$DROPIN" "$BASE/home-applets.sh"; reload_units; fi
        fi
        ;;
    check)
        check
        ;;
    *)
        sed -n '20,25p' "$0"; exit 2
        ;;
esac
