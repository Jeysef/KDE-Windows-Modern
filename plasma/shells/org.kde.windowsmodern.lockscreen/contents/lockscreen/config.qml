import QtQuick
import QtQuick.Controls as QQC2

import org.kde.kirigami as Kirigami

// System Settings → Screen Locking → Appearance. It fills in one cfg_<key>
// per config.xml entry and enables Apply when one changes, so each has to be
// declared here (#43). parentLayout is System Settings' own form, which this
// one lines up with.
Kirigami.FormLayout {
    id: configForm

    property bool cfg_alwaysShowClock: true
    property bool cfg_alwaysShowClockDefault: true
    property bool cfg_showMediaControls: true
    property bool cfg_showMediaControlsDefault: true

    twinFormLayouts: parentLayout

    QQC2.CheckBox {
        Kirigami.FormData.label: i18n("Lock screen:")
        text: i18n("Show clock")
        checked: configForm.cfg_alwaysShowClock
        onToggled: configForm.cfg_alwaysShowClock = checked
    }

    QQC2.CheckBox {
        text: i18n("Show media controls")
        checked: configForm.cfg_showMediaControls
        onToggled: configForm.cfg_showMediaControls = checked
    }
}
