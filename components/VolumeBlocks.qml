pragma ComponentBehavior: Bound
import QtQuick
import qs.theme
import qs.services

// All drives in one strip: a block per volume, its width the size and its height what is used.
// Volumes of one drive stand together. Any number of drives fits.
Item {
    id: root
    property var drives: SystemStats.drives
    property color empty: Colors.layer3
    // The fill while fine, over 85 % and over 95 %.
    property var tones: [Colors.alpha(Colors.ink, 0.72), Colors.yellow, Colors.red]
    readonly property int least: 9
    readonly property int driveGap: 7
    readonly property int volumeGap: 2
    readonly property int volumeCount: drives.reduce((a, d) => a + d.volumes.length, 0)
    readonly property real total: Math.max(1, drives.reduce((a, d) => a + d.volumes.reduce((b, v) => b + v.total, 0), 0))
    // Each block has a least width; the rest is shared out by size.
    readonly property real room: width - volumeCount * least - (drives.length - 1) * driveGap - (volumeCount - drives.length) * volumeGap
    implicitHeight: 30

    Row {
        spacing: root.driveGap
        Repeater {
            model: root.drives.length
            Row {
                id: drive
                required property int index
                readonly property var volumes: root.drives[index]?.volumes ?? []
                spacing: root.volumeGap
                Repeater {
                    model: drive.volumes.length
                    Rectangle {
                        id: block
                        required property int index
                        readonly property var volume: drive.volumes[index] ?? {
                            used: 0,
                            total: 1
                        }
                        width: root.least + Math.max(0, root.room) * volume.total / root.total
                        height: root.height
                        radius: 3
                        color: root.empty
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(2, Math.round(parent.height * Math.min(1, block.volume.used / block.volume.total)))
                            radius: 3
                            color: root.tones[SystemStats.fullLevel(block.volume)]
                        }
                    }
                }
            }
        }
    }
}
