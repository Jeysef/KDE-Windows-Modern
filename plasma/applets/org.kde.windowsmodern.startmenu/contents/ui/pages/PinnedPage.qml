/***************************************************************************
 *   License: GPL-3.0-or-later
 *   Author: Jeysef
 *
 *   Windows 11 pinned page: favorite apps as a grid of icons
 *   (GridItemDelegate). The "All apps >" header toggle asks the shell to
 *   swap in the full alphabetical list.
 ***************************************************************************/

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

import "../components"

ColumnLayout {
    id: pinnedPage

    spacing: Kirigami.Units.largeSpacing

    property alias favoritesList: favoritesListView

    signal showAllAppsRequested
    signal keyNavUpFromList

    // Windows 11 shows pinned apps six to a row.
    readonly property int columns: 6

    function tryActivate(row) {
        if (favoritesListView.count > 0) {
            favoritesListView.currentIndex = Math.min(row, favoritesListView.count - 1);
            favoritesListView.forceActiveFocus();
        }
    }

    function navigateUp() {
        if (favoritesListView.currentIndex < columns) {
            favoritesListView.currentIndex = -1;
            pinnedPage.keyNavUpFromList();
        } else {
            favoritesListView.moveCurrentIndexUp();
        }
    }

    function navigateDown() {
        if (favoritesListView.count === 0) return;
        if (favoritesListView.currentIndex < 0) favoritesListView.currentIndex = 0;
        else favoritesListView.moveCurrentIndexDown();
    }

    function activateCurrent() {
        if (favoritesListView.currentIndex >= 0 && favoritesListView.model) {
            favoritesListView.model.trigger(favoritesListView.currentIndex, "", null);
            root.closeMenu();
        }
    }

    // ── Header row: "Pinned" + spacer + "All apps >" ─────────────────────
    RowLayout {
        id: headerRow
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            text: i18n("Pinned")
            color: Kirigami.Theme.textColor
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.95
            font.weight: Font.DemiBold
            Layout.alignment: Qt.AlignVCenter
        }

        Item { Layout.fillWidth: true }

        AToolButton {
            buttonHeight: 25
            flat: true
            iconName: "go-next"
            text: i18n("All apps")
            Layout.rightMargin: Kirigami.Units.mediumSpacing
            onClicked: pinnedPage.showAllAppsRequested()
        }
    }

    // ── Pinned favorites grid ────────────────────────────────────────────
    GridView {
        id: favoritesListView
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        interactive: true
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: -1
        keyNavigationEnabled: true

        cellWidth: Math.floor(width / pinnedPage.columns)
        cellHeight: Math.round(Kirigami.Units.gridUnit * 4.6)

        // Drag-reorder tracking, read by GridItemDelegate.
        property int draggingIndex: -1
        property int dropTargetIndex: -1

        PlasmaComponents3.ScrollBar.vertical: PlasmaComponents3.ScrollBar {
            policy: PlasmaComponents3.ScrollBar.AsNeeded
        }

        delegate: GridItemDelegate {}

        highlightMoveDuration: 0

        Keys.onUpPressed: event => {
            event.accepted = true;
            pinnedPage.navigateUp();
        }
    }
}
