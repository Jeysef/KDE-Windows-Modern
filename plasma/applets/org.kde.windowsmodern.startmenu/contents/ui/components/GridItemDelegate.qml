/***************************************************************************
 *   License: GPL-3.0-or-later
 *
 *   One pinned app in the Windows 11 Start grid: a large icon with its
 *   name underneath (two lines at most). Click launches, right-click opens
 *   the shared context menu, press-and-drag moves the app to another cell
 *   (view.model.moveRow).
 ***************************************************************************/

import QtQuick

import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

import "../code/tools.js" as Tools
import "../code/theme.js" as Theme

Item {
    id: item

    width: GridView.view ? GridView.view.cellWidth : 0
    height: GridView.view ? GridView.view.cellHeight : 0

    enabled: !model.disabled

    property int itemIndex: model.index
    readonly property var view: GridView.view

    Accessible.role: Accessible.MenuItem
    Accessible.name: model.display !== undefined ? model.display : ""
    Accessible.onPressAction: launchApp()

    property bool _dragging: false
    property point _dragOffset: Qt.point(0, 0)

    // Cell background: hover, keyboard current item, or drop target.
    Rectangle {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing / 2
        radius: Kirigami.Units.smallSpacing
        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                       Kirigami.Theme.textColor.b, Theme.buttonFlatHoverOpacity)
        border.width: isDropTarget ? 2 : 0
        border.color: Kirigami.Theme.highlightColor
        readonly property bool isDropTarget: item.view && !item._dragging
                                             && item.view.draggingIndex >= 0
                                             && item.view.dropTargetIndex === item.itemIndex
                                             && item.view.dropTargetIndex !== item.view.draggingIndex
        opacity: {
            if (item._dragging) return Theme.opacityHidden;
            if (isDropTarget || mouseArea.containsMouse) return Theme.opacityFull;
            if (item.GridView.isCurrentItem) return Theme.listItemCurrentOpacity;
            return Theme.opacityHidden;
        }
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }

    Column {
        id: content
        // Icons line up along the top of the row whether the name takes
        // one line or two.
        anchors.top: parent.top
        anchors.topMargin: Kirigami.Units.largeSpacing
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - Kirigami.Units.smallSpacing * 2
        spacing: Kirigami.Units.smallSpacing
        z: item._dragging ? 10 : 0

        transform: Translate { x: item._dragOffset.x; y: item._dragOffset.y }
        opacity: item._dragging ? Theme.draggingOpacity : Theme.opacityFull

        Kirigami.Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Kirigami.Units.iconSizes.medium
            height: width
            source: model.decoration !== undefined ? model.decoration : ""
            animated: false
        }

        PlasmaComponents3.Label {
            width: parent.width
            text: model.display !== undefined ? model.display : ""
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            color: Kirigami.Theme.textColor
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: item._dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        property point pressPos: Qt.point(-1, -1)

        onPressed: mouse => {
            pressPos = Qt.point(mouse.x, mouse.y);
        }

        onPositionChanged: mouse => {
            if (!(mouse.buttons & Qt.LeftButton) || pressPos.x < 0) return;
            if (!item._dragging) {
                if (Math.abs(mouse.x - pressPos.x) < drag.threshold
                        && Math.abs(mouse.y - pressPos.y) < drag.threshold) return;
                if (!item.view || !item.view.model || typeof item.view.model.moveRow !== "function") return;
                item._dragging = true;
                item.view.draggingIndex = item.itemIndex;
            }
            item._dragOffset = Qt.point(mouse.x - pressPos.x, mouse.y - pressPos.y);
            // The cell under the dragged icon's centre is where it lands.
            var c = item.mapToItem(item.view.contentItem,
                                   item.width / 2 + item._dragOffset.x,
                                   item.height / 2 + item._dragOffset.y);
            var target = item.view.indexAt(c.x, c.y);
            item.view.dropTargetIndex = target >= 0 ? target : item.view.dropTargetIndex;
        }

        onReleased: mouse => {
            pressPos = Qt.point(-1, -1);
            if (item._dragging) {
                var from = item.itemIndex;
                var to = item.view.dropTargetIndex;
                item._dragging = false;
                item._dragOffset = Qt.point(0, 0);
                item.view.draggingIndex = -1;
                item.view.dropTargetIndex = -1;
                if (to >= 0 && to !== from) item.view.model.moveRow(from, to);
                return;
            }
            if (!containsMouse) return;
            if (mouse.button === Qt.RightButton) {
                item.openContextMenu(mouse.x, mouse.y);
                return;
            }
            item.launchApp();
        }
    }

    function launchApp() {
        if (view && view.model && typeof view.model.trigger === "function") {
            view.model.trigger(item.itemIndex, "", null);
            root.closeMenu();
        }
    }

    function openContextMenu(localX, localY) {
        var favModel = (typeof kicker !== "undefined" && kicker.globalFavorites)
                       ? kicker.globalFavorites : null;
        var favId = (model.favoriteId !== undefined) ? model.favoriteId : "";
        var url = (model.url !== undefined) ? model.url : "";
        var actionList = (model.actionList !== undefined) ? model.actionList : null;
        var acts = Tools.buildAppActions(i18n, favModel, favId, url, actionList);
        if (acts.length === 0) return;
        var pos = item.mapToItem(sharedContextMenu, localX, localY);
        sharedContextMenu.open(acts, pos.x, pos.y, {
            model: view ? view.model : null,
            index: item.itemIndex
        });
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
            event.accepted = true;
            launchApp();
        }
    }
}
