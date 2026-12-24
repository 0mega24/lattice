pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// Each processor and graphics card the machine has, then memory. Past four the busiest show. As gauges beside each other or as the lines
// of a table (Config.widgetStyle).
ColumnLayout {
    id: root
    readonly property bool gauges: Config.widgetStyle === "gauges"
    function nameOf(load) {
        // Two graphics cards need their names.
        return shown.filter(l => l.role === load.role).length > 1 || !load.role ? load.name : Tr.t("role." + load.role);
    }
    property bool live: false
    readonly property bool ready: SystemStats.memTotal > 1
    readonly property var shown: SystemStats.top(SystemStats.loads, 4, l => SystemStats.mean(l.key))
    spacing: 4
    Uses {
        on: root.live
        count: by => SystemStats.users += by
    }
    RowLayout {
        visible: root.gauges
        spacing: Math.round(34 * Config.textScale)
        Repeater {
            model: root.gauges ? root.shown.length : 0
            Tile {
                required property int index
                readonly property var load: root.shown[index] ?? SystemStats.loads[0]
                level: load.load / 100
                figure: load.asleep ? Tr.t("state.asleep") : Math.round(load.load)
                words: root.nameOf(load)
                extra: load.temp > 0 ? Math.round(load.temp) + "°" : ""
                extraTone: SystemStats.heatTone(load.temp, Colors.wallDim)
            }
        }
        Tile {
            level: SystemStats.memPercent
            figure: Math.round(100 * SystemStats.memPercent)
            words: Tr.t("dash.memory")
            extra: Math.round(SystemStats.memUsed) + "G"
        }
    }
    Repeater {
        // By number: the readings are a new list each time, the lines stay.
        model: root.gauges ? 0 : root.shown.length
        Reading {
            id: line
            required property int index
            readonly property var load: root.shown[index] ?? SystemStats.loads[0]
            name: root.nameOf(load)
            figure: load.asleep ? Tr.t("state.asleep") : Math.round(load.load)
            tone: load.asleep ? Colors.wallDim : Colors.wallInk
            extra: load.temp > 0 ? Math.round(load.temp) + "°" : ""
            extraTone: SystemStats.heatTone(load.temp, Colors.wallDim)
            values: SystemStats.history[line.load.key] ?? []
        }
    }
    Reading {
        visible: !root.gauges
        name: Tr.t("dash.memory")
        figure: Math.round(100 * SystemStats.memPercent)
        extra: Math.round(SystemStats.memUsed) + "G"
        values: SystemStats.history.ram ?? []
    }
}
