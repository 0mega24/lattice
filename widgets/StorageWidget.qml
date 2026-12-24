pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

// A line for each drive: a stroke cut where each of its volumes is full, and what is free. Past six the fullest ones show. As gauges
// beside each other or as the lines of a table (Config.widgetStyle).
ColumnLayout {
    id: root
    readonly property bool gauges: Config.widgetStyle === "gauges"
    property bool live: false
    readonly property bool ready: SystemStats.volumes.length > 0
    readonly property var tones: [Colors.wallBright, Colors.yellow, Colors.red]
    readonly property var shown: SystemStats.top(SystemStats.drives, 6, d => Math.max(...d.volumes.map(v => v.used / v.total)))
    spacing: 4
    Uses {
        on: root.live
        count: by => SystemStats.watchers += by
    }
    RowLayout {
        visible: root.gauges
        spacing: Math.round(34 * Config.textScale)
        Repeater {
            model: root.gauges ? root.shown.length : 0
            Tile {
                required property int index
                readonly property var volumes: root.shown[index]?.volumes ?? []
                readonly property real total: Math.max(1, volumes.reduce((a, v) => a + v.total, 0))
                readonly property real spare: volumes.reduce((a, v) => a + v.total - v.used, 0)
                level: 1 - spare / total
                tone: root.tones[Math.max(0, ...volumes.map(v => SystemStats.fullLevel(v)))]
                figure: SystemStats.size(spare)
                words: root.shown.length > 1 ? root.shown[index]?.name ?? "" : Tr.t("storage.freeOf", {
                    size: SystemStats.size(total)
                })
            }
        }
    }
    Repeater {
        // By number: the readings are a new list each time, the lines stay.
        model: root.gauges ? 0 : root.shown.length
        Reading {
            id: line
            required property int index
            readonly property var volumes: root.shown[index]?.volumes ?? []
            readonly property real total: Math.max(1, volumes.reduce((a, v) => a + v.total, 0))
            name: root.shown[index]?.name ?? ""
            figure: SystemStats.size(volumes.reduce((a, v) => a + v.total - v.used, 0))
            extra: Tr.t("storage.free")
            Row {
                id: bar
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                spacing: 4
                Repeater {
                    model: line.volumes.length
                    Item {
                        id: part
                        required property int index
                        readonly property var volume: line.volumes[index] ?? {
                            used: 0,
                            total: 1
                        }
                        width: Math.max(4, (bar.width - (line.volumes.length - 1) * bar.spacing) * volume.total / line.total)
                        height: 2
                        Rectangle {
                            anchors.fill: parent
                            color: Colors.alpha(Colors.wallInk, 0.3)
                        }
                        Rectangle {
                            width: Math.max(2, Math.round(parent.width * Math.min(1, part.volume.used / part.volume.total)))
                            height: parent.height
                            color: root.tones[SystemStats.fullLevel(part.volume)]
                        }
                    }
                }
            }
        }
    }
}
