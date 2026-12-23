pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

// A card per graphics card, then the compositor that draws on them.
ColumnLayout {
    id: root
    property bool unfolded: false
    signal toggled
    spacing: Theme.gap
    readonly property var cards: unfolded ? SystemStats.hw.gpus : SystemStats.top(SystemStats.hw.gpus, 2, g => SystemStats.mean(g.key))

    component Card: Rectangle {
        Layout.fillWidth: true
        radius: Theme.inner(Theme.radiusPanel, Theme.gap)
        color: Colors.layer2
    }
    component Stat: ColumnLayout {
        property string label
        property string value
        property color tint: Colors.ink
        spacing: 0
        Label {
            text: parent.value
            color: parent.tint
            weight: Font.DemiBold
        }
        Label {
            text: parent.label
            color: Colors.dim
            font.pixelSize: Theme.textSmall
        }
    }

    Repeater {
        model: root.cards.length
        Card {
            id: gpu
            required property int index
            readonly property var info: root.cards[index] ?? {
                key: "",
                name: "",
                role: ""
            }
            readonly property var now: SystemStats.gpus[info.key] ?? {
                load: 0,
                video: 0,
                temp: 0,
                memUsed: 0,
                memTotal: 0,
                freq: 0,
                maxFreq: 0,
                asleep: false
            }
            readonly property var clients: now.clients ?? []
            implicitHeight: body.implicitHeight + 28
            ColumnLayout {
                id: body
                anchors.fill: parent
                anchors.margins: 14
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                        text: gpu.info.name
                        weight: Font.DemiBold
                    }
                    Label {
                        Layout.fillWidth: true
                        text: gpu.info.role
                        color: Colors.faint
                        font.pixelSize: Theme.textSmall
                    }
                    Label {
                        text: gpu.now.asleep ? "asleep" : gpu.now.freq > 0 ? gpu.now.freq + " of " + gpu.now.maxFreq + " MHz" : "idle"
                        color: Colors.dim
                        font.pixelSize: Theme.textSmall + 1
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 24
                    Stat {
                        Layout.preferredWidth: 58
                        label: "busy"
                        value: gpu.now.load.toFixed(gpu.now.load < 10 ? 1 : 0) + " %"
                    }
                    Stat {
                        Layout.preferredWidth: 58
                        label: "video"
                        value: gpu.now.video.toFixed(gpu.now.video < 10 ? 1 : 0) + " %"
                    }
                    Stat {
                        Layout.preferredWidth: 40
                        visible: gpu.now.temp > 0
                        label: "heat"
                        value: Math.round(gpu.now.temp) + "°"
                        tint: SystemStats.heatTone(gpu.now.temp, Colors.ink)
                    }
                    Stat {
                        Layout.preferredWidth: 96
                        visible: gpu.now.memTotal > 0
                        label: "memory"
                        value: gpu.now.memUsed.toFixed(1) + " of " + Math.round(gpu.now.memTotal) + " GB"
                    }
                    Sparkline {
                        Layout.fillWidth: true
                        implicitHeight: 40
                        capacity: SystemStats.points
                        values: SystemStats.history[gpu.info.key] ?? []
                    }
                }
                // Who uses it. By number, so the rows persist and only their bars move.
                Repeater {
                    model: Math.min(root.cards.length > 1 ? 3 : 4, gpu.clients.length)
                    RowLayout {
                        id: client
                        required property int index
                        readonly property var info: gpu.clients[index] ?? {
                            name: "",
                            pct: 0
                        }
                        Layout.fillWidth: true
                        spacing: 14
                        Label {
                            Layout.preferredWidth: 150
                            text: client.info.name
                            font.pixelSize: Theme.textSmall + 1
                        }
                        Level {
                            Layout.fillWidth: true
                            value: client.info.pct / Math.max(1, gpu.clients[0]?.pct ?? 1)
                        }
                        Label {
                            Layout.preferredWidth: 50
                            horizontalAlignment: Text.AlignRight
                            text: client.info.pct.toFixed(1) + " %"
                            color: Colors.dim
                            font.pixelSize: Theme.textSmall + 1
                        }
                    }
                }
            }
        }
    }
    Fold {
        Layout.leftMargin: Theme.gap
        hidden: SystemStats.hw.gpus.length - root.cards.length
        what: "card"
        note: "all quieter"
        onToggled: root.toggled()
    }

    Card {
        implicitHeight: compositor.implicitHeight + 28
        ColumnLayout {
            id: compositor
            readonly property var s: SystemStats.shale
            readonly property var effects: SystemStats.effects
            readonly property var windows: Object.values(Shale.windows)
            anchors.fill: parent
            anchors.margins: 14
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label {
                    text: "Shale"
                    weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    text: "compositor"
                    color: Colors.faint
                    font.pixelSize: Theme.textSmall
                }
                Label {
                    text: compositor.effects?.renderer ?? "no answer"
                    color: Colors.dim
                    font.pixelSize: Theme.textSmall + 1
                }
            }
            GridLayout {
                Layout.fillWidth: true
                columns: 4
                uniformCellWidths: true
                columnSpacing: 22
                rowSpacing: 8
                Stat {
                    label: "frames per second"
                    value: (compositor.s?.fps ?? 0).toFixed(1)
                }
                Stat {
                    label: "commit, mean"
                    value: (compositor.s?.commitAvg ?? 0).toFixed(2) + " ms"
                }
                Stat {
                    label: "commit, longest"
                    value: (compositor.s?.commitMax ?? 0).toFixed(1) + " ms"
                }
                Stat {
                    label: "blur layers"
                    value: compositor.s?.blurNodes ?? 0
                }
                Stat {
                    label: "windows in view"
                    value: compositor.windows.filter(w => w.visible).length + " of " + compositor.windows.length
                }
                Stat {
                    label: "blur"
                    value: compositor.effects?.blur.enabled ? "on, " + compositor.effects.blur.strength : "off"
                }
                Stat {
                    label: "corners"
                    value: (compositor.effects?.corner.configured_radius ?? 0) + " px"
                }
                Stat {
                    label: "animations"
                    value: compositor.effects?.animation.enabled ? "on" : "off"
                }
            }
            Sparkline {
                Layout.fillWidth: true
                implicitHeight: 48
                capacity: SystemStats.points
                values: SystemStats.fpsHistory
                max: 60
            }
        }
    }
}
