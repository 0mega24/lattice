pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The weather of the place in the settings: now, the next hours and the next days.
Item {
    id: root
    readonly property real k: Config.textScale
    readonly property var days: Weather.days.slice(1, 6)
    readonly property string about: Weather.ready ? Weather.summary : Weather.error || "asking"
    function hour(at) {
        return Config.use24Hour ? String(at).padStart(2, "0") : (at % 12 || 12) + (at < 12 ? " am" : " pm");
    }

    readonly property Component folded: DashFold {
        id: fold
        name: root.about
        large: Weather.ready ? Weather.degrees(Weather.temperature) : "–"
        readonly property int rows: Math.floor((room - 12 * root.k) / (37 * root.k))
        Item {
            width: 1
            height: 14 * root.k
        }
        Repeater {
            model: Math.min(fold.rows, Math.floor((Weather.hours.length - 1) / 2))
            Upright {
                id: line
                required property int index
                readonly property var info: Weather.hours[1 + index * 2]
                height: Math.round(37 * root.k)
                DashText {
                    id: at
                    height: parent.height
                    text: root.hour(line.info?.at ?? 0)
                    color: Colors.glassDim
                }
                Icon {
                    x: (at.width + degrees.x - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    name: line.info?.icon ?? "cloud"
                    size: 19
                    color: Colors.glassBright
                }
                DashText {
                    id: degrees
                    x: parent.width - width
                    height: parent.height
                    text: Weather.degrees(line.info?.temperature ?? 0)
                    weight: Font.Bold
                }
            }
        }
    }

    readonly property Component opened: Item {
        id: sheet
        readonly property var line: Weather.hours.slice(0, 19).map(h => h.temperature)
        readonly property real least: Math.min(...line)
        readonly property real most: Math.max(...line)
        DashHead {
            id: head
            name: Weather.ready ? Weather.degrees(Weather.temperature) + ", " + Weather.summary : root.about
            about: Weather.ready ? [Weather.place, "feels like " + Weather.degrees(Weather.feels), "wind " + Math.round(Weather.wind) + " " + Weather.windUnit].filter(w => w).join(", ") : ""
        }
        Column {
            y: head.height + 6 * root.k
            width: parent.width
            visible: sheet.line.length > 1
            component Marks: Upright {
                id: marks
                property var say: h => ""
                property bool strong: false
                height: Math.round(26 * root.k)
                Repeater {
                    model: 7
                    DashText {
                        required property int index
                        x: index * (marks.width - width) / 6
                        height: parent.height
                        text: Weather.hours[index * 3] ? marks.say(Weather.hours[index * 3]) : ""
                        weight: marks.strong ? Font.Bold : Font.Normal
                        color: marks.strong ? Colors.glassInk : Colors.glassFaint
                    }
                }
            }
            Marks {
                strong: true
                say: h => Weather.degrees(h.temperature)
            }
            Item {
                width: parent.width
                height: Math.round(76 * root.k)
                Sparkline {
                    y: 8
                    width: parent.width
                    height: parent.height - y - 4
                    color: Colors.glassBright
                    even: true
                    interval: 0
                    capacity: sheet.line.length + 1
                    // A calm day stays a calm line: the scale is at least six degrees.
                    values: sheet.line.map(t => 20 + 70 * (t - sheet.least) / Math.max(6, sheet.most - sheet.least))
                }
            }
            Marks {
                say: h => root.hour(h.at) + (Config.use24Hour ? ":00" : "")
            }
        }
        Column {
            id: list
            y: Math.round(188 * root.k)
            width: parent.width
            readonly property real low: Math.min(...root.days.map(d => d.low))
            readonly property real high: Math.max(...root.days.map(d => d.high))
            readonly property real each: (sheet.height - y) / Math.max(1, root.days.length)
            Repeater {
                model: root.days
                Upright {
                    id: day
                    required property var modelData
                    height: list.each
                    DashText {
                        height: parent.height
                        text: Qt.formatDate(day.modelData.day, "ddd")
                        weight: Font.Bold
                    }
                    Icon {
                        x: 64 * root.k
                        anchors.verticalCenter: parent.verticalCenter
                        name: day.modelData.icon
                        size: 20
                        color: Colors.glassBright
                    }
                    DashText {
                        x: 100 * root.k
                        width: 48 * root.k
                        height: parent.height
                        horizontalAlignment: Text.AlignRight
                        text: Weather.degrees(day.modelData.low)
                        color: Colors.glassDim
                    }
                    Rectangle {
                        id: range
                        x: 170 * root.k
                        width: parent.width - x - 70 * root.k
                        anchors.verticalCenter: parent.verticalCenter
                        height: 3
                        color: Colors.alpha(Colors.glassInk, 0.25)
                        readonly property real one: width / Math.max(1, list.high - list.low)
                        Rectangle {
                            x: (day.modelData.low - list.low) * range.one
                            width: Math.max(3, (day.modelData.high - day.modelData.low) * range.one)
                            height: parent.height
                            color: Colors.glassBright
                        }
                    }
                    DashText {
                        x: parent.width - width
                        height: parent.height
                        text: Weather.degrees(day.modelData.high)
                        weight: Font.Bold
                    }
                }
            }
        }
    }
}
