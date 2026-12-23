pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import qs.config
import qs.theme
import qs.services
import qs.components

Panel {
    id: root
    crumb: "controls"
    title: "bluetooth"
    implicitWidth: Theme.panelNarrow + 60
    readonly property var devices: (Bt.adapter?.devices.values ?? []).filter(d => d.paired || d.name).sort((a, b) => b.connected - a.connected || b.paired - a.paired).slice(0, 9)
    keys: (devices.length ? [["1-9", "connect"]] : []).concat(Bt.adapter ? [["r", "radio"], ["s", "scan"]] : []).concat([["⌫", "back"]])
    Component.onDestruction: {
        if (Bt.adapter?.discovering)
            Bt.adapter.discovering = false;
    }

    Entry {
        key: "r"
        icon: "bluetooth"
        label: Bt.adapter ? Bt.adapter.name || "Bluetooth" : "No adapter"
        chip: Bt.enabled ? 1 : 0
        enabled: Bt.adapter !== null && !Bt.pending
        onActivated: Bt.toggle()
    }
    Entry {
        key: "s"
        icon: "search"
        label: Bt.adapter?.discovering ? "Scanning…" : "Scan for devices"
        chip: Bt.adapter?.discovering ? 1 : 0
        enabled: Bt.enabled
        onActivated: Bt.adapter.discovering = !Bt.adapter.discovering
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        implicitHeight: 1
        color: Colors.rule
    }
    Repeater {
        model: root.devices
        Entry {
            required property var modelData
            required property int index
            key: String(index + 1)
            icon: "bluetooth"
            label: modelData.name || modelData.address
            value: modelData.state === BluetoothDeviceState.Connecting ? "connecting" : modelData.connected ? (modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "% · " : "") + "connected" : modelData.paired ? "paired" : "new"
            valueColor: modelData.connected ? Colors.green : Colors.dim
            selected: modelData.connected
            enabled: Bt.enabled
            onActivated: {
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
