import QtQuick
import qs.config
import qs.theme
import qs.components

// A slice of the widget editor with a number: less on its left, more on its right.
WidgetSlice {
    id: root
    property string value: ""
    property string less: ""
    property string greater: ""
    signal stepped(int by)
    told: true
    Repeater {
        model: 3
        Item {
            id: part
            required property int index
            width: index === 1 ? Math.max(20, count.implicitWidth) : 20
            height: parent?.height ?? 0
            Label {
                id: count
                anchors.centerIn: parent
                visible: part.index === 1 || ShellState.altHeld
                use: part.index === 1 ? "words" : "key"
                text: part.index === 1 ? root.value : part.index === 0 ? root.less : root.greater
                weight: Font.Bold
                font.pixelSize: root.letters
                color: Colors.glassInk
            }
            Icon {
                anchors.centerIn: parent
                visible: part.index !== 1 && !ShellState.altHeld
                name: part.index === 0 ? "minus" : "plus"
                size: 18
                color: hand.containsMouse ? Colors.glassInk : Colors.glassDim
            }
            MouseArea {
                id: hand
                anchors.fill: parent
                anchors.margins: -5
                enabled: part.index !== 1
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.stepped(part.index - 1)
            }
        }
    }
}
