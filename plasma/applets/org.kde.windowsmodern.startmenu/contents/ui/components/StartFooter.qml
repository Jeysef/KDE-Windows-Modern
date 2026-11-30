/***************************************************************************
 *   License: GPL-3.0-or-later
 *
 *   Windows 11 Start footer: the user (avatar + name, opens the account
 *   settings) on the left; folder shortcuts and the power button on the
 *   right. The power button only opens the power menu, as on Windows.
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

    // Flat, rounded hover button used for every footer control.
    component FooterButton: Item {
        id: button
        property string toolTip: ""
        property alias hovered: mouse.containsMouse
        signal clicked
        implicitHeight: Math.round(Kirigami.Units.gridUnit * 2.2)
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
        toolTip: i18n("Manage account")
        Layout.preferredWidth: userRow.implicitWidth + Kirigami.Units.largeSpacing * 2
        Layout.maximumWidth: footer.width / 2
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
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, footer.width / 2 - avatar.width - Kirigami.Units.largeSpacing * 3)
                text: kuser.fullName !== "" ? kuser.fullName : kuser.loginName
                elide: Text.ElideRight
            }
        }
    }

    Item { Layout.fillWidth: true }

    // ── Folders ──────────────────────────────────────────────────────
    Repeater {
        model: Plasmoid.configuration.showRightColumn
               ? Locations.visible(Plasmoid.configuration.rightColumnItems) : []

        delegate: FooterButton {
            required property var modelData
            toolTip: i18n(modelData.text)
            Layout.preferredWidth: implicitHeight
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
        Layout.preferredWidth: implicitHeight
        onClicked: footer.powerMenuRequested()

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.smallMedium
            height: width
            source: "system-shutdown"
        }
    }
}
