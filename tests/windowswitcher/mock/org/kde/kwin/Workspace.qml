// Mock of KWin's Workspace singleton: screenOrder[0] is the primary screen.
pragma Singleton
import QtQuick

QtObject {
    property var screenOrder: [
        { geometry: Qt.rect(1920, 0, 2560, 1440) },
        { geometry: Qt.rect(0, 0, 1920, 1080) }
    ]
}
