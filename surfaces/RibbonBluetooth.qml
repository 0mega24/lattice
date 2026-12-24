pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import qs.config
import qs.services

// The Bluetooth devices, those in use first. A click joins or leaves one, `x` forgets it.
Column {
    id: root
    property var panel
    spacing: 2
    readonly property var devices: (Bt.adapter?.devices.values ?? []).filter(d => d.paired || d.name).sort((a, b) => b.connected - a.connected || b.paired - a.paired)
    Component.onDestruction: if (Bt.adapter?.discovering)
        Bt.adapter.discovering = false

    Repeater {
        model: Bt.enabled ? root.devices : []
        RibbonRow {
            required property var modelData
            required property int index
            panel: root.panel
            key: index < 9 ? String(index + 1) : ""
            height: Math.round(1.12 * root.panel.rowTall)
            icon: /head|ear|bud/i.test(modelData.icon) ? "headphones" : /keyboard/.test(modelData.icon) ? "keyboard" : /audio|speaker/.test(modelData.icon) ? "speaker" : /computer|display|video/.test(modelData.icon) ? "monitor" : "bluetooth"
            live: modelData.connected
            words: modelData.name || modelData.address
            about: modelData.state === BluetoothDeviceState.Connecting ? "joining" : modelData.connected ? (modelData.batteryAvailable ? Math.round(modelData.battery * 100) + " % left" : "on") : modelData.paired ? "known" : "new"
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
    RibbonRow {
        panel: root.panel
        key: "s"
        icon: "search"
        words: Bt.adapter?.discovering ? "Looking" : "Look for new devices"
        live: Bt.adapter?.discovering ?? false
        visible: Bt.enabled
        onUsed: Bt.adapter.discovering = !Bt.adapter.discovering
    }
    RibbonRow {
        panel: root.panel
        visible: !Bt.enabled
        told: true
        icon: "bluetooth"
        words: Bt.adapter ? "Bluetooth is off" : "No adapter"
    }
}
