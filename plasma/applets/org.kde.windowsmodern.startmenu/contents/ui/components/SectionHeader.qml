/***************************************************************************
 *   License: GPL-3.0-or-later
 *
 *   Group title in the all-apps list: a letter (A, B, ...) or a category
 *   name, as Windows 11 heads its All apps groups.
 ***************************************************************************/

import QtQuick

import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

PlasmaComponents3.Label {
    width: ListView.view ? ListView.view.width : parent.width
    topPadding: Kirigami.Units.mediumSpacing
    bottomPadding: Kirigami.Units.smallSpacing
    leftPadding: Kirigami.Units.largeSpacing
    color: Kirigami.Theme.textColor
    font.weight: Font.DemiBold
    elide: Text.ElideRight
}
