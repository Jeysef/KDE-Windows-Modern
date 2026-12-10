/***************************************************************************
 *   License: GPL-3.0-or-later
 *   Author: Jeysef; Windows 11 layout by Elie Chazarenc (PR #32)
 *
 *   The Start menu's "Windows 11" layout (Layout setting; Classic is
 *   MenuRepresentation.qml):
 *     ┌────────────────────────────────────────────────┐
 *     │  [ Search for apps, settings, and documents ]  │
 *     │  Pinned                          All apps >    │
 *     │  grid of pinned apps, six to a row             │
 *     ├────────────────────────────────────────────────┤
 *     │  (avatar) Name          folders…   (power)     │
 *     └────────────────────────────────────────────────┘
 *   Search results and the power menu are shared with the Classic layout.
 ***************************************************************************/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kitemmodels 1.0 as KItemModels

import "components"
import "pages"
import "code/tools.js" as Tools
import "code/theme.js" as Theme

Item {
    id: main

    // One row of sortedAppsModel, exposed by name for lookupAppByDisplayName().
    component AppLookupEntry: Item {
        required property int index
        required property var model
        readonly property string displayName: (model.display !== undefined) ? model.display : ""
        readonly property string favoriteId: (model.favoriteId !== undefined) ? model.favoriteId : ""
        readonly property var url: (model.url !== undefined) ? model.url : ""
        readonly property var actionList: (model.actionList !== undefined) ? model.actionList : null
    }

    // This Item's `visible` is only a toggle (flipping it opens or closes the
    // popup); menuShown is whether the popup is actually open.
    readonly property bool menuShown: root.visible

    onVisibleChanged: {
        root.visible = !root.visible
    }

    Plasmoid.status: root.visible ? PlasmaCore.Types.RequiresAttentionStatus : PlasmaCore.Types.PassiveStatus

    PlasmaCore.Dialog {
        id: root

        objectName: "popupWindow"
        flags: Qt.WindowStaysOnTopHint
        location: PlasmaCore.Types.Floating
        hideOnWindowDeactivate: true

        // Opaque mode forces the solid dialog background variant; otherwise
        // let the desktop theme choose between default/translucent.
        backgroundHints: Plasmoid.configuration.menuTranslucency === Theme.menuTranslucencyOpaque
                         ? PlasmaCore.Dialog.SolidBackground
                         : PlasmaCore.Dialog.StandardBackground

        property bool searching: bottomBarContent.searchText !== ""

        // Left-column state: 0 = pinned, 1 = all apps, 2 = search results
        property int leftColumnState: 0

        onSearchingChanged: {
            if (searching) {
                leftColumnState = 2;
                // Reset scroll position when entering search mode.
                searchPage.resultsView.contentY = 0;
                searchPage.resultsView.currentIndex = 0;
            } else {
                leftColumnState = 0;
            }
        }

        onVisibleChanged: {
            if (visible) {
                reposition();
                reset();
            } else {
                leftColumnState = 0;
                sharedContextMenu.close();
                powerMenu.close();
            }
        }

        onHeightChanged: if (visible) reposition()
        onWidthChanged: if (visible) reposition()

        function reposition() {
            var pos = popupPosition(width, height);
            x = pos.x; y = pos.y;
        }

        function toggle() {
            main.visible = !main.visible
        }

        function reset() {
            bottomBarContent.searchText = "";
            leftColumnState = 0;
            // Nothing highlighted until hovered or picked with the arrow keys,
            // as on Windows (a ListView makes its first item current as soon
            // as it has items, so the first pinned app always looked selected).
            pinnedPage.favoritesList.currentIndex = -1;
            allAppsPage.allAppsList.currentIndex = -1;
            // Reset the search filter pills to "All".
            searchPage.resultsView.singleRunner = "";
            // Defer focus until the dialog has finished laying out.
            Qt.callLater(bottomBarContent.focusSearch);
        }

        function closeMenu() {
            root.visible = false;
        }

        function popupPosition(width, height) {
            var screen = kicker.screenGeometry;
            var appletTopLeft = parent.mapToGlobal(0, 0);
            var horizMidPoint = screen.x + (screen.width / 2);
            var vertMidPoint = screen.y + (screen.height / 2);
            var offset = Kirigami.Units.smallSpacing;

            var menuPos = Plasmoid.configuration.displayPosition;

            if (menuPos === 1) {
                // Center of screen
                return Qt.point(horizMidPoint - width / 2, vertMidPoint - height / 2);
            } else if (menuPos === 2) {
                // Center-bottom (above panel)
                return Qt.point(horizMidPoint - width / 2,
                                screen.y + screen.height - height - kicker.height - offset);
            } else if (menuPos === 3) {
                // Left-bottom (above panel, left-aligned)
                return Qt.point(screen.x + offset,
                                screen.y + screen.height - height - kicker.height - offset);
            } else {
                // menuPos 0 — follow panel: center horizontally over the
                // start button, sit flush against the panel's top edge.
                var centerX = appletTopLeft.x + (kicker.width / 2) - (width / 2);
                centerX = Math.max(screen.x + offset,
                                   Math.min(centerX, screen.x + screen.width - width - offset));
                switch (Plasmoid.location) {
                case PlasmaCore.Types.BottomEdge:
                    return Qt.point(centerX, screen.y + screen.height - height - kicker.height - offset);
                case PlasmaCore.Types.TopEdge:
                    return Qt.point(centerX, screen.y + kicker.height + offset);
                case PlasmaCore.Types.LeftEdge:
                    return Qt.point(appletTopLeft.x + kicker.width + offset,
                                    Math.max(screen.y + offset,
                                             Math.min(appletTopLeft.y + (kicker.height / 2) - (height / 2),
                                                      screen.y + screen.height - height - offset)));
                case PlasmaCore.Types.RightEdge:
                    return Qt.point(appletTopLeft.x - width - offset,
                                    Math.max(screen.y + offset,
                                             Math.min(appletTopLeft.y + (kicker.height / 2) - (height / 2),
                                                      screen.y + screen.height - height - offset)));
                default:
                    return Qt.point(centerX, screen.y + screen.height - height - kicker.height - offset);
                }
            }
        }

        FocusScope {
            id: rootItem

            // Windows 11 proportions: about 640 x 720 px at the default
            // font; six pinned columns, five rows before scrolling.
            width: Kirigami.Units.gridUnit * 36
            height: Kirigami.Units.gridUnit * 40
            focus: true

            // Note: do NOT auto-redirect to the search field here.
            // onFocusChanged fires when any child calls forceActiveFocus(),
            // and stealing focus back makes it impossible to type from lists.
            // Initial search focus is handled by reset().

            Plasma5Support.DataSource {
                id: executable
                engine: "executable"
                connectedSources: []

                onNewData: function (source, data) {
                    disconnectSource(source);
                }

                function exec(cmd) {
                    connectSource(cmd);
                }
            }


            KItemModels.KSortFilterProxyModel {
                id: sortedAppsModel

                // allAppsSortMode: 0 name A-Z, 1 name Z-A, 4 by category
                // (AllAppsPage shows its own grouped view). 2 and 3 were
                // "newest/oldest first", which Kicker has no date for: A-Z.
                sortRoleName: "display"
                sortOrder: Plasmoid.configuration.allAppsSortMode === 1 ? Qt.DescendingOrder : Qt.AscendingOrder

                // Map a proxy row through to the source model so delegates
                // can call view.model.trigger(index, ...) uniformly whether
                // the model is the favorites model or this sorted proxy.
                function trigger(row, actionId, argument) {
                    var srcIdx = mapToSource(index(row, 0));
                    if (srcIdx.valid && sourceModel) {
                        return sourceModel.trigger(srcIdx.row, actionId, argument);
                    }
                    return false;
                }

                property var favoritesModel: sourceModel ? sourceModel.favoritesModel : null
            }

            // ── Windows 11 layout: search on top, one page, footer band ───
            SearchBar {
                id: bottomBarContent
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: Kirigami.Units.gridUnit * 1.5
                anchors.leftMargin: Kirigami.Units.gridUnit * 2
                anchors.rightMargin: Kirigami.Units.gridUnit * 2

                onSearchTextChanged: {
                    // Explicitly push the query to Milou ResultsView.
                    searchPage.resultsView.queryString = bottomBarContent.searchText;
                    // Reset scroll to top on new query — only when
                    // the search page is active to avoid warnings
                    // from setting properties on a non-visible view.
                    if (root.leftColumnState === 2) {
                        searchPage.resultsView.contentY = 0;
                        searchPage.resultsView.currentIndex = 0;
                    }
                }
                onSearchFocusResults: rootItem.focusActivePageResults()
                onSearchNavUp: {
                    if (root.leftColumnState === 0) pinnedPage.navigateUp();
                    else if (root.leftColumnState === 1) allAppsPage.navigateUp();
                    else if (root.leftColumnState === 2) searchPage.navigateUp();
                }
                onSearchNavDown: {
                    if (root.leftColumnState === 0) pinnedPage.navigateDown();
                    else if (root.leftColumnState === 1) allAppsPage.navigateDown();
                    else if (root.leftColumnState === 2) searchPage.navigateDown();
                }
                onSearchActivateFirstResult: {
                    rootItem.activateCurrentItem();
                }
                onSearchEscapePressed: {
                    if (bottomBarContent.searchText !== "") {
                        bottomBarContent.searchText = "";
                    } else {
                        root.closeMenu();
                    }
                }
                onTabOut: rootItem.focusActivePageResults()
            }

            // ── Page: pinned / all apps / search results ──────────────────
            ColumnLayout {
                id: pageArea
                anchors.top: bottomBarContent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: footerBand.top
                anchors.topMargin: Kirigami.Units.gridUnit * 1.5
                anchors.bottomMargin: Kirigami.Units.gridUnit
                anchors.leftMargin: Kirigami.Units.gridUnit * 2
                anchors.rightMargin: Kirigami.Units.gridUnit * 2
                spacing: Kirigami.Units.smallSpacing

                Win11PinnedPage {
                    id: pinnedPage
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.leftColumnState === 0
                    onShowAllAppsRequested: {
                        allAppsPage.allAppsList.currentIndex = -1;
                        root.leftColumnState = 1;
                    }
                    onKeyNavUpFromList: bottomBarContent.focusSearch()
                }

                AllAppsPage {
                    id: allAppsPage
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.leftColumnState === 1
                    onBackRequested: {
                        root.leftColumnState = 0;
                    }
                    onKeyNavUpFromList: bottomBarContent.focusSearch()
                }

                SearchPage {
                    id: searchPage
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: root.leftColumnState === 2
                    onContextMenuRequested: function(actions, x, y, context) {
                        var pos = searchPage.mapToItem(sharedContextMenu, x, y)
                        sharedContextMenu.open(actions, pos.x, pos.y, context)
                    }
                }
            }

            // ── Footer band: user · folders · power ──────────────────────
            // It reaches the window's edges, as on Windows 11: the dialog's
            // content sits inside the frame's margins, so the band reaches
            // out by those, and its bottom corners follow the frame's
            // rounding (as large as its margins in the Windows Modern
            // themes). Inset, it was a square box with a dark strip around.
            Rectangle {
                id: footerBand
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: -root.margins.left
                anchors.rightMargin: -root.margins.right
                anchors.bottomMargin: -root.margins.bottom
                bottomLeftRadius: Math.min(root.margins.left, root.margins.bottom)
                bottomRightRadius: Math.min(root.margins.right, root.margins.bottom)
                height: startFooter.implicitHeight + Kirigami.Units.gridUnit * 1.5 + root.margins.bottom
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                               Kirigami.Theme.textColor.b, Theme.buttonFlatBackgroundOpacity / 2)

                Rectangle {
                    anchors.top: parent.top
                    width: parent.width
                    height: 1
                    color: Kirigami.Theme.textColor
                    opacity: Theme.separatorOpacity
                }

                StartFooter {
                    id: startFooter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -root.margins.bottom / 2
                    anchors.leftMargin: Kirigami.Units.gridUnit * 2 + root.margins.left
                    anchors.rightMargin: Kirigami.Units.gridUnit * 2 + root.margins.right
                    executable: executable
                    onLaunched: root.closeMenu()
                    onPowerMenuRequested: {
                        powerMenu.visualParent = startFooter.powerButton;
                        powerMenu.open();
                    }
                }
            }

            // ── Power options popup (in-dialog, not a separate window) ────
            ShutdownMenu {
                id: powerMenu
                anchors.fill: parent
                onClosed: {
                    bottomBarContent.focusSearch();
                }
            }

            // ── Shared context menu for list delegates ─────────────────────
            ContextMenu {
                id: sharedContextMenu
                anchors.fill: parent
                onActionTriggered: function(actionId, argument, context) {
                    rootItem.handleContextAction(actionId, argument, context)
                }
            }

            function handleContextAction(actionId, argument, context) {
                // Milou runner actions: invoke the named action on the
                // current match via ResultsView.runAction().
                if (actionId === "_milou_runner_action" && context && context.kind === "milou") {
                    if (argument && typeof argument.actionIndex !== "undefined") {
                        searchPage.resultsView.currentIndex = argument.matchIndex
                        searchPage.resultsView.runAction(argument.actionIndex)
                    }
                    return
                }

                // "Open" fallback for results with no runner actions
                // (e.g. plain app launches from krunner_services).
                if (actionId === "_milou_open" && context && context.kind === "milou") {
                    if (argument) {
                        searchPage.resultsView.currentIndex = argument.matchIndex
                        searchPage.resultsView.runCurrentIndex(null)
                    }
                    return
                }

                var model = context ? (context.resolvedModel || context.model) : null;
                var idx = context ? (context.resolvedIndex !== undefined ? context.resolvedIndex : context.index) : -1;
                var close = (Tools.triggerAction(model, idx, actionId, argument) === true);
                if (close) {
                    root.closeMenu();
                }
            }

            function focusActivePageResults() {
                if (root.leftColumnState === 0) {
                    pinnedPage.tryActivate(0);
                } else if (root.leftColumnState === 1) {
                    allAppsPage.tryActivate(0);
                } else {
                    searchPage.tryActivate(0, 0);
                }
            }

            function activateCurrentItem() {
                if (root.leftColumnState === 0) {
                    pinnedPage.activateCurrent();
                } else if (root.leftColumnState === 1) {
                    allAppsPage.activateCurrent();
                } else if (root.leftColumnState === 2) {
                    searchPage.activateCurrent();
                }
            }

            // App lookup for search-result context menus: given a display
            // name, find the matching row in sortedAppsModel so the menu can
            // offer the same actions (and trigger them on the right row) as
            // the All Apps list.
            //
            // Scans the helper Repeater's live delegates on demand rather than
            // caching: when the proxy re-sorts it rebinds model data onto the
            // existing delegates, so any cache keyed at creation time goes
            // stale. One linear scan per right-click is negligible.
            // Returns { row, favoriteId, url, actionList } or null.
            function lookupAppByDisplayName(displayName) {
                if (!displayName) return null;
                for (let i = 0; i < appLookupRepeater.count; ++i) {
                    const item = appLookupRepeater.itemAt(i) as AppLookupEntry;
                    if (item && item.displayName === displayName) {
                        return {
                            row: item.index,
                            favoriteId: item.favoriteId,
                            url: item.url,
                            actionList: item.actionList
                        };
                    }
                }
                return null;
            }

            // Off-screen helper that exposes sortedAppsModel's roles by name
            // (QAbstractItemModel roleNames() aren't reachable from QML). A
            // Repeater, not a ListView: it instantiates ALL delegates, while a
            // ListView only creates the ones near its viewport.
            Column {
                x: -9999
                y: -9999
                width: 0
                height: 0
                visible: true

                Repeater {
                    id: appLookupRepeater
                    model: sortedAppsModel
                    delegate: AppLookupEntry {}
                }
            }

            // ── Single global keyboard handler ─────────────────────────────
            //
            // Registered once on rootItem. Any printable character typed
            // anywhere in the menu appends to the search field and switches
            // to the search page. Escape/Backspace route to search or close.
            // Navigation keys (Tab, arrows, Enter) are left for children to
            // handle, and only reach here if no child consumed them.
            Keys.onPressed: event => {

                // Ctrl+digit launches a pinned favorite (1..9).
                if (event.modifiers === Qt.ControlModifier) {
                    var digit = event.key - Qt.Key_1;
                    if (digit >= 0 && digit <= 8) {
                        var count = globalFavorites.count;
                        if (digit < count) {
                            event.accepted = true;
                            globalFavorites.trigger(digit, "", null);
                            root.closeMenu();
                        }
                        return;
                    }
                }

                // Ignore pure modifier presses.
                if (event.key === Qt.Key_Shift || event.key === Qt.Key_Control
                        || event.key === Qt.Key_Alt || event.key === Qt.Key_Meta
                        || event.key === Qt.Key_AltGr) {
                    return;
                }

                // Let Tab/Backtab navigate the focus chain normally.
                if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    return;
                }

                if (event.key === Qt.Key_Escape) {
                    event.accepted = true;
                    if (root.searching) {
                        reset();
                    } else if (root.leftColumnState === 1) {
                        root.leftColumnState = 0;
                        bottomBarContent.focusSearch();
                    } else {
                        root.closeMenu();
                    }
                    return;
                }

                // Backspace from a list: delete last search char.
                if (event.key === Qt.Key_Backspace) {
                    event.accepted = true;
                    bottomBarContent.searchText = bottomBarContent.searchText.slice(0, -1);
                    return;
                }

                // Arrow / Enter / Page / Home / End are navigation: let the
                // focused child handle them.
                if (event.key === Qt.Key_Up || event.key === Qt.Key_Down
                        || event.key === Qt.Key_Left || event.key === Qt.Key_Right
                        || event.key === Qt.Key_Enter || event.key === Qt.Key_Return
                        || event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown
                        || event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                    return;
                }

                // Any other printable character: append directly to the
                // searchText property (aliased to the TextField's text).
                // This works regardless of which item has focus — no need
                // to steal focus or guard on activeFocus.  The onTextChanged
                // → onSearchingChanged chain handles the page switch.
                // When the search field itself has focus it handles its own
                // input natively and this handler never fires.
                if (event.text !== "" && event.text !== "\t"
                        && !(event.modifiers & Qt.ControlModifier)) {
                    event.accepted = true;
                    bottomBarContent.searchText = bottomBarContent.searchText + event.text;
                }
            }
        }

        function setModels() {
            pinnedPage.favoritesList.model = globalFavorites;
            sortedAppsModel.sourceModel = findRowModel(rootModel, "KICKER_ALL_MODEL");
            allAppsPage.allAppsList.model = sortedAppsModel;
        }

        // Locate a rootModel child row by its description.  The Kicker
        // models expose "description" as a Q_PROPERTY (not a data role),
        // so we read it off the model returned by modelForRow().
        function findRowModel(parentModel, description) {
            if (!parentModel) return null;
            for (var i = 0; i < parentModel.rowCount(); i++) {
                var m = parentModel.modelForRow(i);
                if (m && m.description === description) {
                    return m;
                }
            }
            return null;
        }

        Component.onCompleted: {
            rootModel.refreshed.connect(setModels);
            reset();
            rootModel.refresh();
        }

        // rootModel belongs to the applet and outlives this menu, which is
        // destroyed when the Layout setting changes.
        Component.onDestruction: rootModel.refreshed.disconnect(setModels)
    }
}
