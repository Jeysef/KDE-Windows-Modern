import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami
import "../lib" as Lib
import "../js/colorType.js" as ColorType

Lib.Tile {
    id: tile

    property bool darkMode: ColorType.isDark(Kirigami.Theme.backgroundColor)

    label: darkMode ? qsTr("Dark Mode") : qsTr("Light Mode")
    iconSource: darkMode ? "weather-clear-night-symbolic" : "weather-clear-symbolic"
    active: false

    onClicked: {
        var target = darkMode ? Plasmoid.configuration.lightTheme : Plasmoid.configuration.darkTheme;
        if (applyTheme(target)) {
            darkMode = !darkMode;
        }
    }

    onMiddleClicked: {
        var target = !darkMode ? Plasmoid.configuration.darkTheme : Plasmoid.configuration.lightTheme;
        if (applyTheme(target)) {
            darkMode = !darkMode;
        }
    }

    // The executable data source runs its string through /bin/sh, so a theme
    // id from the configuration must be a plain package id: anything with a
    // space, quote, ;, $, backtick or redirection is refused, not executed.
    // (PR #33, @RedHatOnTop)
    function applyTheme(id) {
        if (!/^[A-Za-z0-9][A-Za-z0-9._-]*$/.test(id)) {
            console.warn("ColorSchemeToggle: refusing a theme id that is not a package id:", id);
            return false;
        }
        colorschemeExec.exec("plasma-apply-lookandfeel --apply " + id);
        return true;
    }

    tooltipText: darkMode ? qsTr("Switch to light mode") : qsTr("Switch to dark mode")

    Plasma5Support.DataSource {
        id: colorschemeExec
        engine: "executable"
        connectedSources: []
        onNewData: function (sourceName, data) {
            disconnectSource(sourceName);
        }
        function exec(cmd) {
            connectSource(cmd);
        }
    }
}
