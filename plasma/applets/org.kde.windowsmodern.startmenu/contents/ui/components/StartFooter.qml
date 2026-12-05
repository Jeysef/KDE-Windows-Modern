/***************************************************************************
 *   License: GPL-3.0-or-later
 *
 *   Windows 11 Start footer: the user (avatar + name, opens the account
 *   settings) on the left; folder shortcuts and the power button on the
 *   right. The power button only opens the power menu, as on Windows.
 *   A long name is shortened, and folders that do not fit are left out,
 *   so the power button always stays inside the menu.
 ***************************************************************************/

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons

import "../code/locations.js" as Locations
import "../code/theme.js" as Theme

RowLayout {
    id: footer

    // Runs a shell command (the shell's executable DataSource).
    property var executable: null
    // Exposed as the power menu's visualParent.
    readonly property Item powerButton: powerButton

    signal powerMenuRequested
    signal launched

    spacing: Kirigami.Units.smallSpacing

    KCoreAddons.KUser { id: kuser }

    // Sizes are worked out from the footer's width (set by its anchors) and
    // the number of items, never from the items' own geometry.
    readonly property int buttonSize: Math.round(Kirigami.Units.gridUnit * 2.2)
    // The user button keeps its avatar and, as on Windows 11, room for the
    // start of the name (up to about ten letters); a folder gives way first.
    readonly property int nameReserve: Math.min(Math.ceil(nameLabel.implicitWidth), Kirigami.Units.gridUnit * 4)
    readonly property int userMinWidth: Kirigami.Units.iconSizes.medium + Kirigami.Units.largeSpacing * 3 + nameReserve
    readonly property string userName: kuser.fullName !== "" ? kuser.fullName : kuser.loginName
    readonly property var allFolders: Plasmoid.configuration.showRightColumn
                                      ? Locations.visible(Plasmoid.configuration.rightColumnItems) : []
    // Items: user, spacer, the folders, power: folders + 2 gaps between them.
    // The folders that do not fit beside the user and the power button are
    // left out, rather than pushing the power button out of the menu.
    readonly property int folderCount: Math.max(0, Math.min(allFolders.length,
        Math.floor((width - userMinWidth - buttonSize - spacing * 2) / (buttonSize + spacing))))
    // What is left for the user button once the folders and power are placed.
    readonly property int userAvailableWidth: Math.max(userMinWidth,
        width - folderCount * (buttonSize + spacing) - buttonSize - spacing * 2)

    // Flat, rounded hover button used for every footer control.
    component FooterButton: Item {
        id: button
        property string toolTip: ""
        property alias hovered: mouse.containsMouse
        signal clicked
        implicitHeight: footer.buttonSize
        Accessible.role: Accessible.Button
        Accessible.name: toolTip
        Accessible.onPressAction: button.clicked()

        Rectangle {
            anchors.fill: parent
            radius: Kirigami.Units.smallSpacing
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                           Kirigami.Theme.textColor.b, Theme.buttonFlatHoverOpacity)
            opacity: mouse.containsMouse ? Theme.opacityFull : Theme.opacityHidden
            Behavior on opacity { NumberAnimation { duration: 90 } }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
        PlasmaComponents3.ToolTip.text: toolTip
        PlasmaComponents3.ToolTip.visible: toolTip !== "" && mouse.containsMouse
        PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
    }

    // ── User ─────────────────────────────────────────────────────────
    FooterButton {
        id: userButton
        // A long name is shortened with "…" (or left out for the avatar
        // alone): the tooltip then gives it in full.
        toolTip: nameLabel.visible && !nameLabel.truncated
                 ? i18n("Manage account")
                 : i18nc("@info:tooltip %1 is the user's name", "%1 — Manage account", footer.userName)
        // Text widths are fractional: round up, or a name that just fits gets cut.
        readonly property int naturalWidth: avatar.width + Kirigami.Units.largeSpacing * 3 + Math.ceil(nameLabel.implicitWidth)
        Layout.preferredWidth: Math.min(naturalWidth, footer.userAvailableWidth)
        Layout.minimumWidth: Layout.preferredWidth
        Layout.maximumWidth: Layout.preferredWidth
        onClicked: {
            if (footer.executable) footer.executable.exec("systemsettings kcm_users");
            footer.launched();
        }

        Row {
            id: userRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing

            Item {
                id: avatar
                anchors.verticalCenter: parent.verticalCenter
                width: Kirigami.Units.iconSizes.medium
                height: width

                Image {
                    anchors.fill: parent
                    source: kuser.faceIconUrl.toString() !== "" ? kuser.faceIconUrl : ""
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: avatar.width
                            height: avatar.height
                            radius: avatar.width / 2
                        }
                    }
                }
                // No face picture: the generic user icon.
                Kirigami.Icon {
                    anchors.fill: parent
                    source: "user-identity"
                    visible: kuser.faceIconUrl.toString() === ""
                }
            }

            PlasmaComponents3.Label {
                id: nameLabel
                anchors.verticalCenter: parent.verticalCenter
                width: userButton.Layout.preferredWidth - avatar.width - Kirigami.Units.largeSpacing * 3
                // Shown whole, or shortened when there is room for a few
                // letters; otherwise the avatar alone.
                visible: width >= Math.min(Math.ceil(implicitWidth), Kirigami.Units.gridUnit * 2)
                text: footer.userName
                elide: Text.ElideRight
            }
        }
    }

    Item { Layout.fillWidth: true }

    // ── Folders ──────────────────────────────────────────────────────
    Repeater {
        model: footer.allFolders.slice(0, footer.folderCount)

        delegate: FooterButton {
            required property var modelData
            toolTip: i18n(modelData.text)
            Layout.preferredWidth: footer.buttonSize
            Layout.minimumWidth: footer.buttonSize
            Layout.maximumWidth: footer.buttonSize
            onClicked: {
                if (footer.executable) {
                    footer.executable.exec(Locations.commandOf(modelData, Plasmoid.configuration,
                        i18n("No software updater found. Choose one in the Start menu settings.")));
                }
                footer.launched();
            }

            Kirigami.Icon {
                anchors.centerIn: parent
                width: Kirigami.Units.iconSizes.smallMedium
                height: width
                source: Locations.iconOf(modelData, Plasmoid.configuration)
            }
        }
    }

    // ── Power ────────────────────────────────────────────────────────
    FooterButton {
        id: powerButton
        toolTip: i18n("Power")
        Layout.preferredWidth: footer.buttonSize
        Layout.minimumWidth: footer.buttonSize
        Layout.maximumWidth: footer.buttonSize
        onClicked: footer.powerMenuRequested()

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.smallMedium
            height: width
            source: "system-shutdown"
        }
    }
}
