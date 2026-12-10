/***************************************************************************
 *   License: GPL-3.0-or-later
 *   Author: Jeysef
 *
 *   Start menu configuration UI.
 *   Follows the Start.Next.Menu pattern: FormData.label directly on
 *   controls, not wrapped in Item.
 ***************************************************************************/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Dialogs

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kcmutils as KCM
import org.kde.iconthemes as KIconThemes

import "code/locations.js" as Locations

KCM.SimpleKCM {
    id: configGeneral

    property string cfg_icon: Plasmoid.configuration.icon
    property bool cfg_useCustomButtonImage: Plasmoid.configuration.useCustomButtonImage
    property string cfg_customButtonImage: Plasmoid.configuration.customButtonImage
    property alias cfg_displayPosition: displayPosition.currentIndex
    property alias cfg_showRightColumn: showRightColumn.checked
    property var cfg_footerItems: Plasmoid.configuration.footerItems
    property alias cfg_menuLayout: menuLayout.currentIndex
    property int cfg_allAppsSortMode: Plasmoid.configuration.allAppsSortMode
    property alias cfg_menuTranslucency: menuTranslucency.currentIndex
    property string cfg_updateCommand: Plasmoid.configuration.updateCommand
    property string cfg_updateIcon: Plasmoid.configuration.updateIcon

    // What the automatic Update shortcut would open on this system, and
    // the Icon= of an application picked for it.
    property string detectedUpdater: ""

    Plasma5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        property var handlers: ({})
        onNewData: function (source, data) {
            var handler = handlers[source];
            disconnectSource(source);
            if (handler) handler((data.stdout || "").trim());
        }
        function run(cmd, handler) {
            handlers[cmd] = handler;
            connectSource(cmd);
        }
    }

    Component.onCompleted: {
        // The automatic command, with "exec" turned into "print the choice".
        var probe = Locations.autoUpdateCommand
            .replace('exec "$@"', 'echo "$@" && exit 0')
            .replace(/exec notify-send.*$/, "true");
        shell.run("sh -c " + Locations.shellQuote(probe), function (out) {
            configGeneral.detectedUpdater = out;
        });
    }

    Kirigami.FormLayout {
        anchors.left: parent.left
        anchors.right: parent.right

        // ── Icon ───────────────────────────────────────────────────────
        Button {
            id: iconButton

            Kirigami.FormData.label: i18n("Icon:")

            implicitWidth: previewFrame.width + Kirigami.Units.smallSpacing * 2
            implicitHeight: previewFrame.height + Kirigami.Units.smallSpacing * 2

            checkable: true
            checked: false

            onPressed: iconMenu.opened ? iconMenu.close() : iconMenu.open()

            Kirigami.Icon {
                id: previewFrame
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.large
                height: width
                source: configGeneral.cfg_useCustomButtonImage
                        ? configGeneral.cfg_customButtonImage
                        : configGeneral.cfg_icon
            }

            Menu {
                id: iconMenu
                y: parent.height

                onClosed: iconButton.checked = false

                MenuItem {
                    text: i18nc("@item:inmenu Open icon chooser dialog", "Choose…")
                    icon.name: "document-open-folder"
                    onClicked: iconDialog.open()
                }
                MenuItem {
                    text: i18nc("@item:inmenu Reset icon to default", "Clear Icon")
                    icon.name: "edit-clear"
                    onClicked: {
                        configGeneral.cfg_icon = "start-here"
                        configGeneral.cfg_useCustomButtonImage = false
                    }
                }
            }

            KIconThemes.IconDialog {
                id: iconDialog

                function setCustomButtonImage(image) {
                    configGeneral.cfg_customButtonImage = image
                        || configGeneral.cfg_icon
                        || "start-here"
                    configGeneral.cfg_useCustomButtonImage = true
                }

                onIconNameChanged: setCustomButtonImage(iconName)
            }
        }

        // ── Section separator ──────────────────────────────────────────
        Item {
            Kirigami.FormData.isSection: true
        }

        // ── Layout ─────────────────────────────────────────────────────
        ComboBox {
            id: menuLayout
            Kirigami.FormData.label: i18n("Layout")
            model: [
                i18nc("@item:inlistbox Start menu layout", "Classic"),
                i18nc("@item:inlistbox Start menu layout", "Windows 11"),
            ]
        }

        // ── Display position ───────────────────────────────────────────
        ComboBox {
            Kirigami.FormData.label: i18n("Menu position")
            id: displayPosition
            model: [
                i18n("Default"),
                i18n("Center"),
                i18n("Center bottom"),
                i18n("Left bottom"),
            ]
        }

        // ── Show places column (Classic) ───────────────────────────────
        CheckBox {
            id: showRightColumn
            visible: menuLayout.currentIndex !== 1
            Kirigami.FormData.label: i18n("Show places column")
        }

        // ── Footer folders (Windows 11), as its Start → Folders page ───
        Repeater {
            model: menuLayout.currentIndex === 1 ? Locations.all : []
            delegate: CheckBox {
                required property var modelData
                required property int index
                Kirigami.FormData.label: index === 0 ? i18n("Folders next to the power button:") : ""
                text: i18n(modelData.text)
                checked: configGeneral.cfg_footerItems.indexOf(modelData.key) !== -1
                onToggled: {
                    const keys = Array.from(configGeneral.cfg_footerItems).filter(k => k !== modelData.key);
                    if (checked) {
                        keys.push(modelData.key);
                    }
                    configGeneral.cfg_footerItems = keys;
                }
            }
        }

        // ── All apps sort ──────────────────────────────────────────────
        ComboBox {
            Kirigami.FormData.label: i18n("All apps sort")
            id: allAppsSortMode
            // Stored values keep their old numbers (2 and 3, the dropped
            // date sorts, read as A-Z).
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Name (A-Z)"), value: 0 },
                { text: i18n("Name (Z-A)"), value: 1 },
                { text: i18n("Category"),   value: 4 }
            ]
            // Looked up in the model array itself: indexOfValue() can run
            // before the ComboBox has its model and stay at -1.
            currentIndex: {
                for (var i = 0; i < model.length; i++) {
                    if (model[i].value === configGeneral.cfg_allAppsSortMode) return i;
                }
                return 0;
            }
            onActivated: configGeneral.cfg_allAppsSortMode = currentValue
        }

        // ── Menu translucency ──────────────────────────────────────────
        ComboBox {
            Kirigami.FormData.label: i18n("Menu translucency")
            id: menuTranslucency
            model: [
                i18n("Follow desktop theme"),
                i18n("Translucent"),
                i18n("Opaque")
            ]
        }

        // ── Update shortcut ────────────────────────────────────────────
        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Update shortcut")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Opens:")
            spacing: Kirigami.Units.smallSpacing

            TextField {
                id: updateCommandField
                Layout.preferredWidth: Kirigami.Units.gridUnit * 16
                text: configGeneral.cfg_updateCommand
                placeholderText: configGeneral.detectedUpdater !== ""
                                 ? i18n("Automatic: %1", configGeneral.detectedUpdater)
                                 : i18n("Automatic: no updater found")
                onTextEdited: configGeneral.cfg_updateCommand = text
            }
            Button {
                text: i18n("Choose app…")
                icon.name: "document-open"
                onClicked: appDialog.open()
            }
            Button {
                icon.name: "edit-undo"
                display: AbstractButton.IconOnly
                text: i18n("Automatic")
                enabled: configGeneral.cfg_updateCommand !== ""
                ToolTip.text: text
                ToolTip.visible: hovered
                onClicked: configGeneral.cfg_updateCommand = ""
            }
        }

        Label {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            text: i18n("Leave empty to open this system's software updater (Discover, Pamac, GNOME Software, Mint Update…). Otherwise pick an application or type a command.")
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Icon:")
            spacing: Kirigami.Units.smallSpacing

            Button {
                implicitWidth: Kirigami.Units.iconSizes.large + Kirigami.Units.smallSpacing * 2
                implicitHeight: implicitWidth
                onClicked: updateIconDialog.open()
                Accessible.name: i18n("Choose the Update icon")

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.medium
                    height: width
                    source: configGeneral.cfg_updateIcon !== "" ? configGeneral.cfg_updateIcon
                                                                : "system-software-update"
                }
            }
            Button {
                icon.name: "edit-undo"
                display: AbstractButton.IconOnly
                text: i18n("Default icon")
                enabled: configGeneral.cfg_updateIcon !== ""
                ToolTip.text: text
                ToolTip.visible: hovered
                onClicked: configGeneral.cfg_updateIcon = ""
            }
        }

        KIconThemes.IconDialog {
            id: updateIconDialog
            onIconNameChanged: if (iconName) configGeneral.cfg_updateIcon = iconName
        }

        FileDialog {
            id: appDialog
            title: i18n("Choose the application that installs updates")
            currentFolder: "file:///usr/share/applications"
            nameFilters: [i18n("Applications (*.desktop)")]
            onAccepted: {
                var path = decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, ""));
                // kioclient runs a .desktop file the same way on every distribution.
                configGeneral.cfg_updateCommand = "kioclient exec " + Locations.shellQuote(path);
                shell.run("sed -n 's/^Icon=//p' " + Locations.shellQuote(path) + " | head -n 1",
                          function (icon) { if (icon) configGeneral.cfg_updateIcon = icon; });
            }
        }
    }
}
