pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// A line for each processor and graphics card the machine has, then memory. Past four the busiest show.
ColumnLayout {
    id: root
    property bool live: false
    readonly property bool ready: SystemStats.memTotal > 1
    readonly property var shown: SystemStats.top(SystemStats.loads, 4, l => SystemStats.mean(l.key))
    readonly property int folded: SystemStats.loads.length - shown.length
    readonly property real scale: Config.textScale
    spacing: 7
    Uses {
        on: root.live
        count: by => SystemStats.users += by
    }
    Heading {
        Layout.preferredWidth: 344 * root.scale
        Layout.bottomMargin: 2
        text: "System"
        value: root.folded > 0 ? root.folded + " more, all quieter" : ""
    }
    Repeater {
        // By number: the readings are a new list each time, the lines stay.
        model: root.shown.length
        RowLayout {
            id: line
            required property int index
            readonly property var load: root.shown[index] ?? SystemStats.loads[0]
            Layout.fillWidth: true
            spacing: 8
            Label {
                Layout.preferredWidth: 118 * root.scale
                text: line.load.name
            }
            Sparkline {
                Layout.fillWidth: true
                Layout.preferredHeight: 18
                capacity: SystemStats.points
                values: SystemStats.history[line.load.key] ?? []
                stroke: 1.5
                // No glide: it would redraw this surface every frame, all day.
                interval: 0
            }
            Label {
                Layout.preferredWidth: 48 * root.scale
                horizontalAlignment: Text.AlignRight
                text: line.load.asleep ? "asleep" : Math.round(line.load.load) + " %"
                color: line.load.asleep ? Colors.faint : Colors.ink
            }
            Label {
                Layout.preferredWidth: 32 * root.scale
                horizontalAlignment: Text.AlignRight
                text: line.load.temp > 0 ? Math.round(line.load.temp) + "°" : ""
                color: SystemStats.heatTone(line.load.temp, Colors.dim)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Label {
            Layout.preferredWidth: 118 * root.scale
            text: "Memory"
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 6
            radius: 2
            color: Colors.layer3
            Rectangle {
                width: Math.round(parent.width * SystemStats.memPercent)
                height: parent.height
                radius: 2
                color: Colors.accent
            }
        }
        Label {
            Layout.preferredWidth: 88 * root.scale
            horizontalAlignment: Text.AlignRight
            text: SystemStats.memUsed.toFixed(1) + " GB"
        }
    }
}
