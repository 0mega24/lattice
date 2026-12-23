import QtQuick
import qs.config
import qs.theme

// A key and what it does, for the line of keys at the foot of a panel.
// With `run` a click does the same.
Row {
    id: root
    property string key
    property string text
    property var run: null
    spacing: 6
    KeyChip {
        id: chip
        key: root.key
        tone: Colors.ink
    }
    Label {
        text: root.text
        mono: !chip.quiet
        font.pixelSize: Theme.textHint
        color: mouse.containsMouse ? Colors.ink : Colors.faint
        height: 18
        opacity: Config.keyLabels !== "alt" || ShellState.altHeld ? 1 : 0
        MouseArea {
            id: mouse
            x: -parent.x
            width: root.width
            height: root.height
            enabled: root.run !== null
            hoverEnabled: enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: root.run()
        }
    }
}
