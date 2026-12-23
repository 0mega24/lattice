pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services

// One line per physical drive: its name, a bar filled from the left, what is free. A drive with
// more volumes splits its bar by their sizes. Past `most` drives the fullest ones show.
ColumnLayout {
    id: root
    property int most: 6
    property color ink: Colors.ink
    property color soft: Colors.dim
    property color edge: "transparent"
    property color empty: Colors.layer3
    // The fill while fine, over 85 % and over 95 %.
    property var tones: [Colors.accent, Colors.yellow, Colors.red]
    readonly property var shown: SystemStats.top(SystemStats.drives, most, d => Math.max(...d.volumes.map(v => v.used / v.total)))
    readonly property int folded: SystemStats.drives.length - shown.length
    spacing: 5

    Repeater {
        // By number: the readings are a new list each time, the lines stay.
        model: root.shown.length
        RowLayout {
            id: line
            required property int index
            readonly property var drive: root.shown[index] ?? {
                name: "",
                volumes: []
            }
            readonly property real total: Math.max(1, drive.volumes.reduce((a, v) => a + v.total, 0))
            readonly property int level: drive.volumes.reduce((a, v) => Math.max(a, SystemStats.fullLevel(v)), 0)
            Layout.fillWidth: true
            spacing: 10
            Label {
                Layout.preferredWidth: 104
                text: line.drive.name
                elide: Text.ElideRight
                color: root.soft
                font.pixelSize: 13
                font.weight: Font.DemiBold
                style: Text.Outline
                styleColor: root.edge
            }
            Row {
                id: bar
                Layout.fillWidth: true
                Layout.preferredHeight: 6
                spacing: 2
                Repeater {
                    model: line.drive.volumes.length
                    Rectangle {
                        id: part
                        required property int index
                        readonly property var volume: line.drive.volumes[index] ?? {
                            used: 0,
                            total: 1
                        }
                        width: Math.max(4, (bar.width - (line.drive.volumes.length - 1) * bar.spacing) * volume.total / line.total)
                        height: bar.height
                        radius: 2
                        color: root.empty
                        Rectangle {
                            width: Math.max(2, Math.round(parent.width * Math.min(1, part.volume.used / part.volume.total)))
                            height: parent.height
                            radius: 2
                            color: root.tones[SystemStats.fullLevel(part.volume)]
                        }
                    }
                }
            }
            Label {
                Layout.preferredWidth: 62
                horizontalAlignment: Text.AlignRight
                text: SystemStats.size(line.drive.volumes.reduce((a, v) => a + v.total - v.used, 0))
                color: line.level > 0 ? root.tones[line.level] : root.ink
                font.pixelSize: 13
                font.weight: Font.DemiBold
                style: Text.Outline
                styleColor: root.edge
            }
        }
    }
    Label {
        visible: root.folded > 0
        text: root.folded + " more, all emptier"
        color: root.soft
        font.pixelSize: 13
        font.weight: Font.DemiBold
        style: Text.Outline
        styleColor: root.edge
    }
}
