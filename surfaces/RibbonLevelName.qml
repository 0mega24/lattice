import QtQuick
import qs.config
import qs.theme
import qs.components

// The name and the number of a column beside it. A press mutes it, the wheel moves it, as on the column.
Item {
    id: root
    property var panel
    property var level // the column
    property string words
    width: parent?.width ?? 0
    height: panel?.rowTall ?? 34
    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusBar
        color: Colors.alpha(Colors.accent, hand.containsMouse || root.level?.focused || root.level?.under ? 0.16 : 0)
        Behavior on color {
            ColorAnimation {
                duration: Motion.fast2
            }
        }
    }
    Label {
        x: 14
        width: figure.x - x - 12
        height: parent.height
        text: root.words
        textFormat: Text.PlainText
        maximumLineCount: 1
        font.pixelSize: root.panel?.letters ?? 15
        color: root.level?.off ? Colors.glassFaint : Colors.glassInk
    }
    Label {
        id: figure
        x: parent.width - 14 - width
        height: parent.height
        text: root.level?.off ? Tr.t("level.muted") : Math.round(100 * (root.level?.value ?? 0))
        weight: Font.Bold
        font.pixelSize: root.panel?.letters ?? 15
        color: root.level?.off ? Colors.glassFaint : Colors.glassInk
    }
    MouseArea {
        id: hand
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.level?.used()
        onWheel: w => root.level?.adjusted(w.angleDelta.y > 0 ? 1 : -1)
    }
}
