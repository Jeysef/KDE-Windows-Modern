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
        darkMode = !darkMode;
        applyTheme(target);
    }

    onMiddleClicked: {
        darkMode = !darkMode;
        var target = darkMode ? Plasmoid.configuration.darkTheme : Plasmoid.configuration.lightTheme;
        applyTheme(target);
    }

    // The executable data source runs its string through /bin/sh, so a theme id
    // taken from configuration must be a plain package id. Anything with a
    // space, quote, semicolon, $, backtick or redirection is refused instead of
    // executed: configuration is writable by anything that can edit
    // plasma-org.kde.plasma.desktop-appletsrc.
    function applyTheme(id) {
        if (!/^[A-Za-z0-9][A-Za-z0-9._-]*$/.test(id)) {
            console.warn("ColorSchemeToggle: refusing theme id that is not a package id:", id);
            return;
        }
        colorschemeExec.exec("plasma-apply-lookandfeel --apply " + id);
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
