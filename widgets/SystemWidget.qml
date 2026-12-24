pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

// A line for each processor and graphics card the machine has, then memory. Past four the busiest show.
ColumnLayout {
    id: root
    property bool live: false
    readonly property bool ready: SystemStats.memTotal > 1
    readonly property var shown: SystemStats.top(SystemStats.loads, 4, l => SystemStats.mean(l.key))
    spacing: 4
    Uses {
        on: root.live
        count: by => SystemStats.users += by
    }
    component Graph: Sparkline {
        anchors.fill: parent
        capacity: SystemStats.points
        color: Colors.wallBright
        filled: false
        // No glide: it would redraw this surface every frame, all day.
        interval: 0
    }
    Repeater {
        // By number: the readings are a new list each time, the lines stay.
        model: root.shown.length
        Reading {
            id: line
            required property int index
            readonly property var load: root.shown[index] ?? SystemStats.loads[0]
            // Two graphics cards need their names.
            name: root.shown.filter(l => l.role === load.role).length > 1 || !load.role ? load.name : load.role
            figure: load.asleep ? "asleep" : Math.round(load.load)
            tone: load.asleep ? Colors.wallDim : Colors.wallInk
            extra: load.temp > 0 ? Math.round(load.temp) + "°" : ""
            extraTone: SystemStats.heatTone(load.temp, Colors.wallDim)
            Graph {
                values: SystemStats.history[line.load.key] ?? []
            }
        }
    }
    Reading {
        name: "memory"
        figure: Math.round(100 * SystemStats.memPercent)
        extra: Math.round(SystemStats.memUsed) + "G"
        Graph {
            values: SystemStats.history.ram ?? []
        }
    }
}
