// The lock screen's page in System Settings → Screen Locking → Appearance.
// System Settings (kscreenlocker's ShellConfig.qml) sets a cfg_<key>
// property per config.xml entry and enables Apply when one changes, so the
// page must declare them (#43: "Show clock" left Apply disabled).

import QtQuick
import QtTest
import org.kde.kirigami as Kirigami

Item {
    id: root
    width: 600
    height: 400

    // The page reads these from System Settings' own page.
    property alias parentLayout: twin
    function i18n(text) { return text; }
    function i18nd(domain, text) { return text; }

    Kirigami.FormLayout { id: twin }

    Loader {
        id: loader
        anchors.fill: parent
        source: "../../plasma/shells/org.kde.windowsmodern.lockscreen/contents/lockscreen/config.qml"
    }

    TestCase {
        name: "LockScreenConfig"
        when: windowShown

        function checkBox(name, item) {
            item = item || loader.item;
            if (item.text === name && item.checked !== undefined) {
                return item;
            }
            for (const child of item.children) {
                const found = checkBox(name, child);
                if (found) {
                    return found;
                }
            }
            return null;
        }

        function test_toggle_data() {
            return [
                { tag: "clock", key: "cfg_alwaysShowClock", text: "Show clock" },
                { tag: "media", key: "cfg_showMediaControls", text: "Show media controls" }
            ];
        }

        // A click changes the cfg_ property (Apply), and a value set from
        // outside (Reset, Defaults) still reaches the check box afterwards.
        function test_toggle(row) {
            const page = loader.item;
            verify(page, "the page loads");
            verify(page[row.key + "Changed"] !== undefined, row.key + " is declared, so System Settings can watch it");
            page[row.key] = true;
            const box = checkBox(row.text);
            verify(box, "a check box for it");
            verify(box.checked);

            let changes = 0;
            const count = () => ++changes;
            page[row.key + "Changed"].connect(count);
            mouseClick(box);
            compare(page[row.key], false);
            compare(changes, 1, "one change reported");
            page[row.key] = true;
            verify(box.checked, "follows a value set from outside");
            page[row.key + "Changed"].disconnect(count);
        }
    }
}
