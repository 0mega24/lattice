pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

// The machine on one page: what works (a line over time per part, all on one scale), what is full.
Rectangle {
    id: root
    property bool unfolded: false
    signal toggled
    readonly property int nameWidth: 136
    readonly property var loads: unfolded ? SystemStats.loads : SystemStats.top(SystemStats.loads, 4, l => SystemStats.mean(l.key))
    readonly property var memories: unfolded ? SystemStats.memories : SystemStats.top(SystemStats.memories, 3, m => m.key === "ram" ? 2 : m.used / m.total)
    readonly property var drives: unfolded ? SystemStats.drives : SystemStats.top(SystemStats.drives, 6, d => Math.max(...d.volumes.map(v => v.used / v.total)))
    implicitHeight: page.implicitHeight + 32
    radius: Theme.inner(Theme.radiusPanel, Theme.gap)
    color: Colors.layer2

    component Heading: RowLayout {
        property string text
        property string note
        Layout.fillWidth: true
        Layout.topMargin: 8
        Label {
            Layout.fillWidth: true
            text: parent.text
            color: Colors.faint
            font.pixelSize: Theme.textSmall
        }
        Label {
            text: parent.note
            color: Colors.faint
            font.pixelSize: Theme.textSmall
        }
    }
    component Name: Label {
        Layout.preferredWidth: root.nameWidth
        elide: Text.ElideRight
    }
    component Value: Label {
        horizontalAlignment: Text.AlignRight
    }

    ColumnLayout {
        id: page
        anchors.fill: parent
        anchors.margins: 16
        spacing: 6

        Heading {
            Layout.topMargin: 0
            text: "Working"
            note: "last 80 seconds"
        }
        Repeater {
            // By number: the readings are a new list each time, the rows stay.
            model: root.loads.length
            RowLayout {
                id: load
                required property int index
                readonly property var info: root.loads[index] ?? SystemStats.loads[0]
                Layout.fillWidth: true
                spacing: 12
                Name {
                    text: load.info.name
                }
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Colors.rule
                    }
                    Sparkline {
                        anchors.fill: parent
                        capacity: SystemStats.points
                        values: SystemStats.history[load.info.key] ?? []
                    }
                }
                Value {
                    Layout.preferredWidth: 56
                    text: load.info.asleep ? "asleep" : Math.round(load.info.load) + " %"
                }
                Value {
                    Layout.preferredWidth: 34
                    text: load.info.temp > 0 ? Math.round(load.info.temp) + "°" : ""
                    color: SystemStats.heatTone(load.info.temp, Colors.ink)
                }
            }
        }
        Fold {
            hidden: SystemStats.loads.length - root.loads.length
            what: "device"
            note: "all quieter"
            onToggled: root.toggled()
        }

        Heading {
            text: "Memory"
        }
        Repeater {
            model: root.memories.length
            RowLayout {
                id: memory
                required property int index
                readonly property var info: root.memories[index] ?? SystemStats.memories[0]
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                spacing: 12
                Name {
                    text: memory.info.name
                }
                Level {
                    Layout.fillWidth: true
                    value: memory.info.used / Math.max(1, memory.info.total)
                }
                Value {
                    Layout.preferredWidth: 132
                    text: memory.info.used.toFixed(1) + " of " + Math.round(memory.info.total) + " GB"
                }
            }
        }
        Fold {
            hidden: SystemStats.memories.length - root.memories.length
            what: "card"
            note: "all emptier"
            onToggled: root.toggled()
        }
        RowLayout {
            id: power
            readonly property var battery: UPower.displayDevice
            readonly property bool charging: battery.state === UPowerDeviceState.Charging
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            visible: battery.isPresent
            spacing: 12
            Name {
                text: power.charging ? "Battery, charging" : "Battery"
            }
            Level {
                Layout.fillWidth: true
                value: power.battery.percentage
                fill: power.battery.percentage * 100 < Config.batteryLow ? Colors.red : Colors.green
            }
            Value {
                Layout.preferredWidth: 132
                text: Math.round(power.battery.percentage * 100) + " %"
            }
        }

        Heading {
            text: "Storage"
            note: SystemStats.size(SystemStats.free) + " free"
        }
        Repeater {
            model: root.drives.length
            RowLayout {
                id: drive
                required property int index
                readonly property var info: root.drives[index] ?? {
                    key: "",
                    name: "",
                    volumes: []
                }
                readonly property var traffic: SystemStats.traffic[info.key]
                Layout.fillWidth: true
                spacing: 12
                Name {
                    text: drive.info.name
                }
                VolumeBars {
                    Layout.fillWidth: true
                    volumes: drive.info.volumes
                }
                Value {
                    Layout.preferredWidth: 100
                    text: SystemStats.size(drive.info.volumes.reduce((a, v) => a + v.total - v.used, 0)) + " free"
                }
                Value {
                    Layout.preferredWidth: 76
                    text: (drive.traffic?.rate ?? 0) < 100000 ? "idle" : (drive.traffic.rate / 1e6).toFixed(drive.traffic.rate < 1e7 ? 1 : 0) + " MB/s"
                    color: Colors.faint
                }
                Value {
                    Layout.preferredWidth: 34
                    text: drive.traffic?.temp > 0 ? Math.round(drive.traffic.temp) + "°" : ""
                    color: SystemStats.heatTone(drive.traffic?.temp ?? 0, Colors.ink)
                }
            }
        }
        Fold {
            hidden: SystemStats.drives.length - root.drives.length
            what: "drive"
            note: "all emptier"
            onToggled: root.toggled()
        }
        ShareList {
            Layout.preferredWidth: 1 // wraps instead of widening the panel
            Layout.fillWidth: true
            Layout.topMargin: 6
        }
    }
}
