/***************************************************************************
 *   License: GPL-3.0-or-later
 *
 *   The Start menu's Places shortcuts: Classic's places column
 *   (SystemLocationsColumn, rightColumnItems picks and orders them by key)
 *   and the Windows 11 footer's folders (StartFooter, footerItems).
 ***************************************************************************/
.pragma library

// The "Update" shortcut, unless the user picked an app in the settings:
// the first software updater this distribution has, on its updates page.
var autoUpdateCommand =
    "for c in 'plasma-discover --mode update' 'pamac-manager --updates' "
    + "'gnome-software --mode updates' 'mintupdate' 'update-manager' 'octopi' "
    + "'dnfdragora --update-only'; do "
    + "set -- $c; command -v \"$1\" >/dev/null 2>&1 && exec \"$@\"; done; "
    + "exec notify-send -a Start -i system-software-update \"$0\"";

// QT_TR_NOOP marks the label for extraction (po/extract.sh); the caller
// translates it with i18n(). i18n() itself is not reachable from a
// .pragma library file.
var all = [
    { key: "home",      text: QT_TR_NOOP("Home"),         icon: "user-home",              command: "xdg-open $HOME" },
    { key: "documents", text: QT_TR_NOOP("Documents"),    icon: "folder-documents",       command: "xdg-open $(xdg-user-dir DOCUMENTS)" },
    { key: "pictures",  text: QT_TR_NOOP("Pictures"),     icon: "folder-pictures",        command: "xdg-open $(xdg-user-dir PICTURES)" },
    { key: "music",     text: QT_TR_NOOP("Music"),        icon: "folder-music",           command: "xdg-open $(xdg-user-dir MUSIC)" },
    { key: "downloads", text: QT_TR_NOOP("Downloads"),    icon: "folder-download",        command: "xdg-open $(xdg-user-dir DOWNLOAD)" },
    { key: "recent",    text: QT_TR_NOOP("Recent Items"), icon: "document-open-recent",   command: "dolphin recentlyused:/files" },
    { key: "thispc",    text: QT_TR_NOOP("This PC"),      icon: "computer",               command: "dolphin" },
    { key: "update",    text: QT_TR_NOOP("Update"),       icon: "system-software-update", command: autoUpdateCommand },
    { key: "terminal",  text: QT_TR_NOOP("Terminal"),     icon: "utilities-terminal",     command: "T=$(kreadconfig6 --file kdeglobals --group General --key TerminalApplication); command -v ${T:-konsole} >/dev/null 2>&1 && exec ${T:-konsole} || exec alacritty" },
    // Run opens the Run box, as Win+R does (KRunner).
    { key: "run",       text: QT_TR_NOOP("Run..."),       icon: "system-run",             command: "krunner" },
    { key: "settings",  text: QT_TR_NOOP("Settings"),     icon: "preferences-system",     command: "systemsettings" }
];

// Command and icon of an entry, with the user's choice for "Update"
// (updateCommand / updateIcon; empty means automatic / default).
// noUpdaterText: the translated message shown when no updater is found.
function commandOf(entry, config, noUpdaterText) {
    if (entry.key !== "update") return entry.command;
    if (config.updateCommand) return config.updateCommand;
    // $0 of the sh -c script: the message, passed safely quoted.
    return "sh -c " + shellQuote(entry.command) + " " + shellQuote(noUpdaterText);
}

function iconOf(entry, config) {
    return (entry.key === "update" && config.updateIcon) ? config.updateIcon : entry.icon;
}

function shellQuote(s) {
    return "'" + String(s).replace(/'/g, "'\\''") + "'";
}

// The entries whose keys are listed, in the order of `all`; none for an
// empty list (the Windows 11 footer's folders, ticked in the settings).
function picked(keys) {
    var out = [];
    for (var j = 0; j < all.length; j++) {
        if (keys && keys.indexOf(all[j].key) !== -1) {
            out.push(all[j]);
        }
    }
    return out;
}

// The configured entries, in the configured order; all of them when the
// list is empty or names nothing known.
function visible(keys) {
    if (!keys || keys.length === 0) {
        return all;
    }
    var out = [];
    for (var i = 0; i < keys.length; i++) {
        for (var j = 0; j < all.length; j++) {
            if (all[j].key === keys[i]) {
                out.push(all[j]);
                break;
            }
        }
    }
    return out.length > 0 ? out : all;
}
