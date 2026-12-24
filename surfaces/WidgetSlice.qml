import QtQuick
import qs.config
import qs.theme
import qs.components

// A slice of a line of the widget editor: its key and its words, on the chosen ground when it is on.
Item {
    id: root
    property int letters: 15
    property alias key: label.key
    property alias words: label.words
    property bool on: false
    // Only told: no press.
    property bool told: false
    signal used
    width: label.implicitWidth + 36 + Config.pieceGap
    height: parent?.height ?? 0
    Piece {
        x: Config.pieceGap / 2
        width: parent.width - Config.pieceGap
        height: parent.height
        before: Theme.tanChosen
        color: root.on ? Colors.glassChosen : hand.containsMouse ? Colors.blend(Colors.glass, Colors.accent, 0.18) : Colors.glass
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
    }
    WordKey {
        id: label
        anchors.centerIn: parent
        font.pixelSize: root.letters
        color: root.on ? Colors.glassInk : Colors.glassDim
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        enabled: !root.told
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.used()
    }
}
