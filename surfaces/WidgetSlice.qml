import QtQuick
import qs.config
import qs.theme
import qs.components

// A slice of a line of the widget editor: a sign and words, on the chosen ground when it is on. With alt the sign is its key.
Item {
    id: root
    property int letters: 15
    property string key: ""
    property string icon: ""
    property string words: ""
    property bool strong: on
    property bool on: false
    // Only told: no press.
    property bool told: false
    // How far it goes past the side of the screen.
    property real past: 0
    property real pastRight: 0
    default property alias more: extra.data
    signal used
    readonly property bool keyed: key !== "" && ShellState.altHeld
    implicitWidth: row.implicitWidth + 40
    height: parent?.height ?? 0
    Piece {
        x: root.past ? -root.past : Config.pieceGap / 2
        width: parent.width - x + (root.pastRight || -Config.pieceGap / 2)
        height: parent.height
        before: Theme.tanChosen
        color: root.on ? Colors.glassChosen : hand.containsMouse ? Colors.blend(Colors.glass, Colors.accent, 0.18) : Colors.glass
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate1
            }
        }
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        enabled: !root.told
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.used()
    }
    Row {
        id: row
        anchors.centerIn: parent
        height: parent.height
        spacing: 10
        Item {
            visible: root.icon !== "" || root.keyed
            width: 20
            height: parent.height
            Icon {
                anchors.centerIn: parent
                visible: !root.keyed
                name: root.icon
                size: 20
                color: root.on ? Colors.glassBright : Colors.glassDim
            }
            Label {
                anchors.centerIn: parent
                visible: root.keyed
                use: "key"
                text: root.key
                font.pixelSize: root.letters
                color: Colors.glassBright
            }
        }
        Label {
            visible: text !== ""
            height: parent.height
            text: root.words
            weight: root.strong ? Font.Bold : Font.Normal
            font.pixelSize: root.letters
            color: root.on || root.strong ? Colors.glassInk : Colors.glassDim
        }
        Row {
            id: extra
            visible: children.length > 0
            height: parent.height
            spacing: 14
        }
    }
}
