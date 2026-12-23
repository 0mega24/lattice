pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services
import qs.components

// Every drive with every volume on it, the small ones too.
ColumnLayout {
    id: root
    spacing: Theme.gap
    Repeater {
        model: SystemStats.hw.drives.length
        Rectangle {
            id: drive
            required property int index
            readonly property var info: SystemStats.hw.drives[index] ?? {
                key: "",
                name: "",
                bus: "",
                volumes: []
            }
            readonly property var traffic: SystemStats.traffic[info.key]
            Layout.fillWidth: true
            implicitHeight: volumes.implicitHeight + 28
            radius: Theme.inner(Theme.radiusPanel, Theme.gap)
            color: Colors.layer2
            ColumnLayout {
                id: volumes
                anchors.fill: parent
                anchors.margins: 14
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Label {
                        text: drive.info.name
                        font.weight: Font.DemiBold
                    }
                    Label {
                        Layout.fillWidth: true
                        text: [drive.info.bus, drive.info.key].filter(t => t).join(" · ")
                        color: Colors.faint
                        font.pixelSize: Theme.textSmall
                    }
                    Label {
                        text: (drive.traffic?.rate ?? 0) < 100000 ? "idle" : (drive.traffic.rate / 1e6).toFixed(1) + " MB/s"
                        color: Colors.dim
                        font.pixelSize: Theme.textSmall + 1
                    }
                    Label {
                        Layout.preferredWidth: 34
                        visible: drive.traffic?.temp > 0
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(drive.traffic?.temp ?? 0) + "°"
                        color: SystemStats.heatTone(drive.traffic?.temp ?? 0, Colors.ink)
                        font.pixelSize: Theme.textSmall + 1
                    }
                }
                Repeater {
                    model: drive.info.volumes.length
                    RowLayout {
                        id: volume
                        required property int index
                        readonly property var info: drive.info.volumes[index] ?? {
                            mount: "",
                            fs: "",
                            used: 0,
                            total: 1
                        }
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        spacing: 14
                        Label {
                            Layout.preferredWidth: 150
                            text: volume.info.mount
                        }
                        Label {
                            Layout.preferredWidth: 84
                            text: volume.info.fs
                            color: Colors.faint
                            font.pixelSize: Theme.textSmall
                        }
                        Level {
                            Layout.fillWidth: true
                            value: volume.info.used / volume.info.total
                            fill: SystemStats.fullTone(volume.info, Colors.alpha(Colors.ink, 0.6))
                        }
                        Label {
                            Layout.preferredWidth: 40
                            horizontalAlignment: Text.AlignRight
                            text: Math.round(100 * volume.info.used / volume.info.total) + " %"
                            color: SystemStats.fullTone(volume.info, Colors.ink)
                        }
                        Label {
                            Layout.preferredWidth: 208
                            horizontalAlignment: Text.AlignRight
                            text: SystemStats.size(volume.info.total - volume.info.used) + " free of " + SystemStats.size(volume.info.total)
                            color: Colors.dim
                            font.pixelSize: Theme.textSmall + 1
                        }
                    }
                }
            }
        }
    }
    ShareList {
        Layout.preferredWidth: 1 // wraps instead of widening the panel
        Layout.fillWidth: true
        Layout.margins: Theme.gap
    }
}
