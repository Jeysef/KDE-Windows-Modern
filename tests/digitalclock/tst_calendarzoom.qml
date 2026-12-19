// The flyout calendar's zoom levels: the header zooms out month → year →
// decade, picking a tile zooms back in, and the arrows, Page Up/Down and
// the wheel page by month, year or decade. Uses mock Plasmoid and
// calendar backend modules (mock/).

import QtQuick
import QtTest
import "../../plasma/applets/org.kde.windowsmodern.digitalclock/contents/ui"

Item {
    id: root
    width: 400
    height: 500

    // CalendarView reads these from the applet's root, as in main.qml.
    property date currentTime: new Date(2026, 10, 16, 12, 0)   // Monday 16 November 2026
    property bool expanded: true
    function i18n(text) { return text; }
    function i18nc(context, text) { return text; }

    CalendarView {
        id: view
        width: 320
        focus: true
    }

    TestCase {
        name: "CalendarZoom"
        when: windowShown

        function findAll(item, predicate, out) {
            out = out || [];
            if (predicate(item)) {
                out.push(item);
            }
            for (const child of item.children) {
                findAll(child, predicate, out);
            }
            return out;
        }

        // An item the user can see: it and all its ancestors are visible and opaque.
        function shown(item) {
            for (let it = item; it && it !== root; it = it.parent) {
                if (!it.visible || it.opacity === 0) {
                    return false;
                }
            }
            return true;
        }

        // The only bold text in the calendar.
        function headerTitle() {
            return findAll(view, it => it.contentWidth !== undefined && it.font !== undefined && it.font.bold)[0];
        }

        function navButton(up) {
            return findAll(view, it => it.glyphColor !== undefined && it.up === up)[0];
        }

        // Tiles of the year/decade view currently on screen.
        function tiles() {
            return findAll(view, it => it.modelData !== undefined && it.modelData.isDimmed !== undefined && shown(it));
        }

        function tile(text) {
            return tiles().find(t => t.modelData.text === text);
        }

        function days() {
            return findAll(view, it => it.dayData !== undefined && shown(it));
        }

        // Waits until the zoom transition has finished.
        function settle() {
            const levels = findAll(view, it => it.level !== undefined && it.active !== undefined);
            compare(levels.length, 3);
            tryVerify(() => levels.every(l => l.opacity === (l.active ? 1 : 0)
                                              && l.scale === (l.active ? 1 : (view.zoom > l.level ? 0.9 : 1.1))));
        }

        function clickHeader() {
            const title = headerTitle();
            mouseClick(title, Math.min(10, title.contentWidth / 2), title.height / 2);
            settle();
        }

        function wheel(step) {
            mouseWheel(view, view.width / 2, view.height * 0.7, 0, step < 0 ? 120 : -120);
        }

        function init() {
            view.resetToToday();
            view.forceActiveFocus();
            settle();
        }

        function test_monthView() {
            compare(view.zoom, CalendarView.Zoom.Month);
            compare(headerTitle().text, Qt.locale().standaloneMonthName(10, Locale.LongFormat) + " 2026");
            compare(days().length, 42);
            compare(tiles().length, 0);
        }

        // Visible text items showing exactly this text.
        function labels(text) {
            return findAll(view, it => it.text === text && it.font !== undefined && shown(it));
        }

        function test_headerZoomsOut() {
            const monthHeight = view.height;
            const titleColor = String(headerTitle().color);   // a copy, not a live reference
            clickHeader();
            compare(view.zoom, CalendarView.Zoom.Year);
            compare(headerTitle().text, "2026");
            compare(days().length, 0);
            const months = tiles();
            compare(months.length, 16);
            compare(months.filter(t => t.modelData.isCurrent).map(t => t.modelData.text),
                    [Qt.locale().standaloneMonthName(10, Locale.ShortFormat)]);
            compare(months.filter(t => t.modelData.isDimmed).length, 4);
            // Each January is captioned with its year, like Windows.
            compare(months.map(t => t.modelData.caption).filter(c => c), ["2026", "2027"]);
            compare(labels("2027").length, 1);
            compare(String(headerTitle().color), titleColor);
            compare(view.height, monthHeight, "zooming out must not resize the calendar");

            clickHeader();
            compare(view.zoom, CalendarView.Zoom.Decade);
            compare(headerTitle().text, "2020 – 2029");
            const years = tiles();
            compare(years.map(t => t.modelData.text)[0], "2017");
            compare(years.map(t => t.modelData.text)[15], "2032");
            compare(years.filter(t => t.modelData.isCurrent).map(t => t.modelData.text), ["2026"]);
            compare(years.filter(t => t.modelData.isDimmed).map(t => t.modelData.text),
                    ["2017", "2018", "2019", "2030", "2031", "2032"]);

            // The decade view is the last level: the header is greyed and does nothing.
            verify(String(headerTitle().color) !== titleColor, "title should be greyed");
            clickHeader();
            compare(view.zoom, CalendarView.Zoom.Decade);
            compare(view.height, monthHeight);
        }

        function test_pickingZoomsIn() {
            clickHeader();
            clickHeader();
            mouseClick(tile("2031"));
            settle();
            compare(view.zoom, CalendarView.Zoom.Year);
            compare(headerTitle().text, "2031");

            mouseClick(tile(Qt.locale().standaloneMonthName(2, Locale.ShortFormat)));
            settle();
            compare(view.zoom, CalendarView.Zoom.Month);
            compare(view.displayedYear, 2031);
            compare(view.displayedMonth, 2);
            compare(days().length, 42);
        }

        // A touchpad sends many small deltas per swipe: a page per 120
        // units added up, not one per event (a swipe skipped a year).
        // From Karim0x1's fork.
        function test_touchpadPagesPerNotch() {
            const start = view.displayedMonth;
            for (let i = 0; i < 7; ++i) {
                mouseWheel(view, view.width / 2, view.height * 0.7, 0, -15);
            }
            compare(view.displayedMonth, start, "less than a notch turns no page");
            mouseWheel(view, view.width / 2, view.height * 0.7, 0, -15);
            compare(view.displayedMonth, (start + 1) % 12, "a notch's worth turns one page");
            for (let i = 0; i < 16; ++i) {
                mouseWheel(view, view.width / 2, view.height * 0.7, 0, -15);
            }
            compare(view.displayedMonth, (start + 3) % 12);
            // Back the other way: starts afresh, a notch back is one page.
            for (let i = 0; i < 8; ++i) {
                mouseWheel(view, view.width / 2, view.height * 0.7, 0, 15);
            }
            compare(view.displayedMonth, (start + 2) % 12);
        }

        // A sideways swipe (no vertical delta) turns no page.
        function test_horizontalScrollKeepsMonth() {
            const start = view.displayedMonth;
            for (let i = 0; i < 10; ++i) {
                mouseWheel(view, view.width / 2, view.height * 0.7, -40, 0);
            }
            compare(view.displayedMonth, start);
        }

        function test_dimmedMonthOpensNextYear() {
            clickHeader();
            const january = tiles().filter(t => t.modelData.text === Qt.locale().standaloneMonthName(0, Locale.ShortFormat));
            compare(january.length, 2);
            mouseClick(january[1]);
            settle();
            compare(view.zoom, CalendarView.Zoom.Month);
            compare(view.displayedYear, 2027);
            compare(view.displayedMonth, 0);
        }

        function test_wheelPages() {
            wheel(1);
            compare(view.displayedMonth, 11);
            wheel(-1);
            wheel(-1);
            compare(view.displayedMonth, 9);
            compare(view.zoom, CalendarView.Zoom.Month);

            clickHeader();
            wheel(1);
            compare(view.displayedYear, 2027);
            compare(headerTitle().text, "2027");
            wheel(-1);
            wheel(-1);
            compare(view.displayedYear, 2025);

            clickHeader();
            wheel(1);
            compare(headerTitle().text, "2030 – 2039");
            wheel(-1);
            wheel(-1);
            compare(headerTitle().text, "2010 – 2019");
            compare(view.zoom, CalendarView.Zoom.Decade);
        }

        function test_arrowsPageByLevel() {
            mouseClick(navButton(false));
            compare(view.displayedMonth, 11);
            mouseClick(navButton(true));
            compare(view.displayedMonth, 10);

            clickHeader();
            mouseClick(navButton(false));
            compare(view.displayedYear, 2027);
            compare(view.displayedMonth, 10);

            clickHeader();
            mouseClick(navButton(true));
            compare(headerTitle().text, "2010 – 2019");
        }

        function test_dimmedYearOpensIt() {
            clickHeader();
            clickHeader();
            mouseClick(tile("2018"));
            settle();
            compare(view.zoom, CalendarView.Zoom.Year);
            compare(headerTitle().text, "2018");
        }

        // Like Windows, reopening the flyout shows today's month.
        function test_reopenShowsToday() {
            clickHeader();
            clickHeader();
            wheel(1);
            compare(headerTitle().text, "2030 – 2039");
            root.expanded = false;
            compare(view.zoom, CalendarView.Zoom.Decade);
            root.expanded = true;
            settle();
            compare(view.zoom, CalendarView.Zoom.Month);
            compare(view.displayedYear, 2026);
            compare(view.displayedMonth, 10);
            compare(days().length, 42);
        }

        function test_keyboard() {
            // Month view: arrows move the selection, Page Down flips the month.
            keyClick(Qt.Key_Right);
            compare(view.selectedDate.getDate(), 17);
            keyClick(Qt.Key_PageDown);
            compare(view.displayedMonth, 11);

            // Zoomed out: Page Up/Down page by year, arrows leave the selection alone.
            clickHeader();
            keyClick(Qt.Key_PageUp);
            compare(view.displayedYear, 2025);
            keyClick(Qt.Key_Left);
            keyClick(Qt.Key_Down);
            compare(view.selectedDate.getDate(), 17);
            compare(view.zoom, CalendarView.Zoom.Year);

            // Escape is left to the popup (it closes the flyout).
            keyClick(Qt.Key_Escape);
            compare(view.zoom, CalendarView.Zoom.Year);

            // Home goes back to today's month.
            keyClick(Qt.Key_Home);
            settle();
            compare(view.zoom, CalendarView.Zoom.Month);
            compare(view.displayedYear, 2026);
            compare(view.displayedMonth, 10);
        }
    }
}
