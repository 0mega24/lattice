pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The busiest processes, by processor or by memory. Bars are against the busiest one in the list.
Item {
    id: root
    property bool byMem: false
    readonly property real k: Config.textScale
    readonly property var rows: (byMem ? SystemStats.processes.byMem : SystemStats.processes.byCpu) ?? []
    readonly property real mostCpu: Math.max(1, ...rows.map(r => r.cpu))
    readonly property real mostMem: Math.max(1, ...rows.map(r => r.mem))
    readonly property real figure: 68 * k
    // The number of the process goes first when it is narrow.
    readonly property real pid: width < 560 * k ? 0 : 72 * k
    // The name and the two bars share the rest.
    readonly property real share: (width - pid - 2 * figure - 5 * 12) / 3
    function step(d) {
        return list.step(d);
    }
    Upright {
        id: head
        height: Math.round(28 * root.k)
        DashText {
            height: parent.height
            width: root.share + root.pid + 20
            text: Tr.t("count.processes", {
                n: SystemStats.processes.count ?? 0
            })
            color: Colors.glassFaint
        }
        Repeater {
            model: [[Tr.t("dash.processor"), false], [Tr.t("dash.memory"), true]]
            DashText {
                required property var modelData
                required property int index
                x: root.share + root.pid + 24 + index * (root.share + root.figure + 24)
                height: parent.height
                width: root.share + root.figure
                text: modelData[0] + (ShellState.altHeld ? "  s" : "")
                weight: root.byMem === modelData[1] ? Font.Bold : Font.Normal
                color: root.byMem === modelData[1] ? Colors.glassBright : Colors.glassFaint
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.byMem = parent.modelData[1]
                }
            }
        }
    }
    DashScroll {
        id: list
        y: head.height
        width: parent.width
        height: parent.height - y
        Repeater {
            // By place: a new reading changes the values where they stand.
            model: Math.min(12, root.rows.length)
            Item {
                id: one
                required property int index
                readonly property var row: root.rows[index] ?? null
                width: root.width
                height: Math.round(28 * root.k)
                Upright {
                    height: parent.height
                    DashText {
                        height: parent.height
                        width: root.share
                        text: one.row?.name ?? ""
                    }
                    DashText {
                        x: root.share
                        height: parent.height
                        width: root.pid
                        visible: width > 0
                        horizontalAlignment: Text.AlignRight
                        text: one.row?.pid ?? ""
                        color: Colors.glassFaint
                    }
                    DashText {
                        x: 2 * root.share + root.pid + 24
                        height: parent.height
                        width: root.figure
                        horizontalAlignment: Text.AlignRight
                        text: (one.row?.cpu ?? 0).toFixed(1) + " %"
                        weight: root.byMem ? Font.Normal : Font.Bold
                    }
                    DashText {
                        x: parent.width - width
                        height: parent.height
                        width: root.figure + 8
                        horizontalAlignment: Text.AlignRight
                        readonly property real mb: one.row?.mem ?? 0
                        text: mb >= 1024 ? (mb / 1024).toFixed(1) + " GB" : mb.toFixed(0) + " MB"
                        weight: root.byMem ? Font.Bold : Font.Normal
                    }
                }
                DashBar {
                    x: root.share + root.pid + 24
                    y: (parent.height - height) / 2
                    width: root.share
                    height: Math.round(10 * root.k)
                    value: (one.row?.cpu ?? 0) / root.mostCpu
                    tone: (one.row?.cpu ?? 0) >= 80 ? Colors.mix(Colors.raised, Colors.red, 0.65) : Colors.glassChosen
                }
                DashBar {
                    x: 2 * root.share + root.pid + root.figure + 48
                    y: (parent.height - height) / 2
                    width: root.share
                    height: Math.round(10 * root.k)
                    value: (one.row?.mem ?? 0) / root.mostMem
                }
            }
        }
    }
}
