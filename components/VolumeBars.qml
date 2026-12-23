pragma ComponentBehavior: Bound
import QtQuick
import qs.theme
import qs.services

// The volumes of one drive side by side, by size, each filled from the left with its name inside.
Item {
    id: root
    property var volumes: []
    readonly property int least: 92
    readonly property real total: Math.max(1, volumes.reduce((a, v) => a + v.total, 0))
    readonly property real room: Math.max(0, width - volumes.length * least - (volumes.length - 1) * row.spacing)
    implicitHeight: 24
    Row {
        id: row
        spacing: 3
        Repeater {
            model: root.volumes.length
            Rectangle {
                id: block
                required property int index
                readonly property var volume: root.volumes[index] ?? {
                    mount: "",
                    used: 0,
                    total: 1
                }
                readonly property real part: Math.min(1, volume.used / volume.total)
                width: root.least + root.room * volume.total / root.total
                height: root.height
                radius: Theme.radiusChip
                color: Colors.layer3
                Rectangle {
                    width: Math.max(4, parent.width * block.part)
                    height: parent.height
                    radius: parent.radius
                    color: Colors.alpha(SystemStats.fullTone(block.volume, Colors.ink), SystemStats.fullLevel(block.volume) > 0 ? 0.38 : 0.2)
                }
                Label {
                    anchors.left: parent.left
                    anchors.right: percent.left
                    anchors.margins: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: block.volume.mount
                    font.pixelSize: Theme.textSmall + 1
                }
                Label {
                    id: percent
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(100 * block.part) + " %"
                    font.pixelSize: Theme.textSmall + 1
                }
            }
        }
    }
}
