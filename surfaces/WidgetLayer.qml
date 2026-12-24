pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.components

// Where something on the wallpaper lies: its name and the choices, as slices of a line.
Row {
    id: root
    property int letters: 15
    // How far the name goes past the side of the screen.
    property real past: 0
    property string words
    property string key
    property var choices: []
    property string current
    signal picked(string name)
    height: parent?.height ?? 0
    Item {
        width: root.past + name.implicitWidth + 40
        height: parent.height
        Piece {
            x: root.past ? 0 : Config.pieceGap / 2
            width: parent.width - x - Config.pieceGap / 2
            height: parent.height
            before: Theme.tanChosen
            color: Colors.glass
        }
        WordKey {
            id: name
            x: root.past + 20
            anchors.verticalCenter: parent.verticalCenter
            key: root.key
            words: root.words
            font.pixelSize: root.letters
            color: Colors.glassInk
        }
    }
    Repeater {
        model: root.choices
        WidgetSlice {
            required property var modelData
            letters: root.letters
            words: modelData[1]
            on: root.current === modelData[0]
            onUsed: root.picked(modelData[0])
        }
    }
}
