/***************************************************************************
 *   License: GPL-3.0-or-later
 *   Author: Jeysef
 *
 *   StartAllBack-style all-apps page: a vertical alphabetical list using
 *   ListItemDelegate, with Windows 11's letter headers; or, sorted by
 *   category, one titled group per application category.  Shown in place of the pinned list when "All Programs"
 *   is toggled — the shell swaps the left column content rather than using
 *   a SwipeView page.
 ***************************************************************************/

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.kicker 0.1 as Kicker
import org.kde.kirigami as Kirigami

import "../components"

ColumnLayout {
    id: allAppsPage

    spacing: Kirigami.Units.largeSpacing

    property alias allAppsList: allAppsListView

    // Sort mode 4: grouped by category (a separate view; the keyboard
    // walks only the alphabetical list).
    readonly property bool byCategory: Plasmoid.configuration.allAppsSortMode === 4

    signal backRequested
    signal keyNavUpFromList

    function tryActivate(row) {
        if (byCategory) return;
        if (allAppsListView.count > 0) {
            allAppsListView.currentIndex = Math.min(row, allAppsListView.count - 1);
        }
    }

    function navigateUp() {
        if (byCategory) return;
        if (allAppsListView.count > 0) {
            allAppsListView.currentIndex = Math.max(0, allAppsListView.currentIndex - 1);
        }
    }

    function navigateDown() {
        if (byCategory) return;
        if (allAppsListView.count > 0) {
            allAppsListView.currentIndex = Math.min(allAppsListView.count - 1, allAppsListView.currentIndex + 1);
        }
    }

    function activateCurrent() {
        if (byCategory) return;
        if (allAppsListView.currentIndex >= 0 && allAppsListView.model) {
            allAppsListView.model.trigger(allAppsListView.currentIndex, "", null);
            root.closeMenu();
        }
    }

    // ── Header row: "All apps" + spacer + "< Back" (right-aligned) ──────
    RowLayout {
        id: headerRow
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            text: i18n("All apps")
            color: Kirigami.Theme.textColor
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.95
            font.weight: Font.DemiBold
            Layout.alignment: Qt.AlignVCenter
        }

        Item { Layout.fillWidth: true }

        AToolButton {
            flat: true
            iconName: "go-previous"
            text: i18n("Back")
            buttonHeight: 25
            Layout.rightMargin: Kirigami.Units.mediumSpacing
            onClicked: allAppsPage.backRequested()
        }
    }

    // ── All apps vertical list ───────────────────────────────────────────
    ListView {
        id: allAppsListView
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        interactive: true
        spacing: Kirigami.Units.smallSpacing / 2
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: -1

        // Room for the scrollbar while it shows, so it does not cover the
        // rows' text and highlight. Row heights do not depend on width, so
        // this cannot feed back into whether the scrollbar is needed.
        readonly property real scrollGutter: allAppsScrollBar.visible ? allAppsScrollBar.width : 0

        PlasmaComponents3.ScrollBar.vertical: PlasmaComponents3.ScrollBar {
            id: allAppsScrollBar
            policy: PlasmaComponents3.ScrollBar.AsNeeded
        }

        visible: !allAppsPage.byCategory

        delegate: ListItemDelegate {
            iconSize: Kirigami.Units.iconSizes.smallMedium
        }

        section.property: "display"
        section.criteria: ViewSection.FirstCharacter
        section.delegate: SectionHeader {
            required property string section
            text: section
        }

        highlightMoveDuration: 0

        Keys.onUpPressed: event => {
            if (currentIndex <= 0) {
                event.accepted = true;
                allAppsPage.keyNavUpFromList();
            }
        }
    }
    // ── By category: one titled group per menu category ─────────────────
    Loader {
        Layout.fillWidth: true
        Layout.fillHeight: true
        active: allAppsPage.byCategory
        visible: active

        sourceComponent: ListView {
            id: categoryList
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: -1

            // Room for the scrollbar while it shows, so it does not cover the
            // rows' text and highlight. Row heights do not depend on width, so
            // this cannot feed back into whether the scrollbar is needed.
            readonly property real scrollGutter: categoryScrollBar.visible ? categoryScrollBar.width : 0

            PlasmaComponents3.ScrollBar.vertical: PlasmaComponents3.ScrollBar {
                id: categoryScrollBar
                policy: PlasmaComponents3.ScrollBar.AsNeeded
            }

            // Categories as the XDG menu has them (Office, Graphics, ...),
            // sorted by name; row 0 is the flat "All applications" list.
            model: Kicker.RootModel {
                id: categoryModel
                autoPopulate: false
                appletInterface: kicker
                flat: false
                sorted: true
                showSeparators: false
                showAllApps: true
                showAllAppsCategorized: true
                showRecentApps: false
                showRecentDocs: false
                showPowerSession: false
                Component.onCompleted: refresh()
            }

            delegate: Column {
                id: group
                required property int index
                required property var model
                readonly property var apps: {
                    var m = categoryModel.modelForRow(index);
                    return (m && m.description !== "KICKER_ALL_MODEL" && m.count > 0) ? m : null;
                }
                width: ListView.view.width - ListView.view.scrollGutter
                visible: apps !== null
                height: visible ? implicitHeight : 0

                SectionHeader {
                    text: group.model.display !== undefined ? group.model.display : ""
                }

                ListView {
                    width: parent.width
                    height: contentHeight
                    interactive: false
                    spacing: Kirigami.Units.smallSpacing / 2
                    currentIndex: -1
                    model: group.apps
                    delegate: ListItemDelegate {
                        iconSize: Kirigami.Units.iconSizes.smallMedium
                    }
                }
            }
        }
    }
}
