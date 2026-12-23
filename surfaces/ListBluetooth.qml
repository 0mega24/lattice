pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import qs.config
import qs.services

// The Bluetooth devices, those in use first. A click joins or leaves one, `x` forgets it. It looks for new ones
// while it is open.
Column {
    id: root
    spacing: 2
    property int letters
    readonly property var devices: (Bt.adapter?.devices.values ?? []).filter(d => d.paired || d.name).sort((a, b) => b.connected - a.connected || b.paired - a.paired)
    Component.onDestruction: if (Bt.adapter?.discovering)
        Bt.adapter.discovering = false

    ControlRow {
        key: "s"
        letters: root.letters
        icon: "search"
        words: Bt.adapter?.discovering ? "Scanning" : Bt.adapter ? "Scan for devices" : "No adapter"
        on: Bt.adapter?.discovering ?? false
        enabled: Bt.enabled
        onUsed: Bt.adapter.discovering = !Bt.adapter.discovering
    }
    Repeater {
        model: root.devices
        ControlRow {
            required property var modelData
            required property int index
            key: index < 9 ? String(index + 1) : ""
            letters: root.letters
            icon: "bluetooth"
            words: modelData.name || modelData.address
            about: modelData.state === BluetoothDeviceState.Connecting ? "connecting" : modelData.connected ? (modelData.batteryAvailable ? Math.round(modelData.battery * 100) + " %  " : "") + "connected" : modelData.paired ? "paired" : "new"
            on: modelData.connected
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
