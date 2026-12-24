pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import qs.config
import qs.services

// The Bluetooth devices, those in use first. A click joins or leaves one, `x` forgets it.
Column {
    id: root
    property var panel
    spacing: panel.gap
    // The values stand below each other, cut at one place.
    readonly property real cut: Math.max(0, ...[...children].map(c => c.ends ?? 0))
    readonly property real wish: Math.max(0, ...[...children].map(c => c.wish ?? 0))
    readonly property var devices: (Bt.adapter?.devices.values ?? []).filter(d => d.paired || d.name).sort((a, b) => b.connected - a.connected || b.paired - a.paired)
    Component.onDestruction: if (Bt.adapter?.discovering)
        Bt.adapter.discovering = false

    ControlPack {
        panel: root.panel
        ControlRow {
            panel: root.panel
            key: "r"
            icon: "bluetooth"
            words: "Bluetooth"
            about: Bt.adapter ? Bt.enabled ? "on" : "off" : "no adapter"
            live: Bt.enabled
            enabled: Bt.adapter !== null && !Bt.pending
            onUsed: Bt.toggle()
        }
        ControlRow {
            panel: root.panel
            key: "s"
            icon: "search"
            words: Bt.adapter?.discovering ? "Scanning" : "Scan"
            live: Bt.adapter?.discovering ?? false
            enabled: Bt.enabled
            onUsed: Bt.adapter.discovering = !Bt.adapter.discovering
        }
    }
    Repeater {
        model: root.devices
        ControlRow {
            cut: root.cut
            required property var modelData
            required property int index
            panel: root.panel
            key: index < 9 ? String(index + 1) : ""
            icon: modelData.connected ? "check" : ""
            live: modelData.connected
            words: modelData.name || modelData.address
            about: modelData.state === BluetoothDeviceState.Connecting ? "joins" : modelData.connected ? (modelData.batteryAvailable ? Math.round(modelData.battery * 100) + " %" : "on") : modelData.paired ? "paired" : "new"
            enabled: Bt.enabled
            drops: modelData.paired
            onDropped: modelData.forget()
            onUsed: {
                if (modelData.connected)
                    modelData.disconnect();
                else if (modelData.paired)
                    modelData.connect();
                else
                    modelData.pair();
            }
        }
    }
}
