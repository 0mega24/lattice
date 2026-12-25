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
            // To join it again it must be paired again: a second press.
            property bool sure: false
            Timer {
                running: parent.sure
                interval: 4000
                onTriggered: parent.sure = false
            }
            panel: root.panel
            key: index < 9 ? String(index + 1) : ""
            icon: /head|ear|bud/i.test(modelData.icon) ? "headphones" : /keyboard/.test(modelData.icon) ? "keyboard" : /audio|speaker/.test(modelData.icon) ? "speaker" : /computer|display|video/.test(modelData.icon) ? "monitor" : "bluetooth"
            live: modelData.connected
            words: modelData.name || modelData.address
            about: sure ? Tr.t("bluetooth.sure") : modelData.state === BluetoothDeviceState.Connecting ? Tr.t("state.connecting") : modelData.connected ? (modelData.batteryAvailable ? Tr.t("bluetooth.battery", {
                    n: Math.round(modelData.battery * 100)
                }) : Tr.t("state.connected")) : modelData.paired ? Tr.t("bluetooth.paired") : Tr.t("bluetooth.new")
            enabled: Bt.enabled
            drops: modelData.paired
            onDropped: sure ? modelData.forget() : sure = true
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
        visible: Bt.enabled && root.devices.length === 0
        told: true
        words: Tr.t("bluetooth.empty")
    }
    RibbonRow {
        panel: root.panel
        key: "s"
        icon: "search"
        words: Bt.adapter?.discovering ? Tr.t("bluetooth.scanning") : Tr.t("bluetooth.scan")
        live: Bt.adapter?.discovering ?? false
        visible: Bt.enabled
        onUsed: Bt.adapter.discovering = !Bt.adapter.discovering
    }
    RibbonRow {
        panel: root.panel
        visible: !Bt.adapter
        told: true
        words: Tr.t("bluetooth.none")
    }
}
