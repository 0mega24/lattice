pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The networks and tunnels, below their row. A click joins one; `x` leaves the one in use.
Column {
    id: root
    property var panel
    spacing: 2
    // For the head of the piece: a cable has no row here.
    readonly property string said: Network.wired || Network.status.hasWifi !== true ? Switches.all.network.about : ""
    // The password gives the keys back to the panel.
    signal done
    // The network that waits for a password, if any.
    property var tried: null
    readonly property var asking: Network.locked ? tried : null
    readonly property var wifi: Network.connections.find(c => c.type === "802-11-wireless") ?? null
    function scan() {
        if (Network.status.wifi)
            Network.run({
                action: "scan"
            });
    }
    Component.onCompleted: scan()

    Item {
        visible: trouble.text !== ""
        width: root.width
        height: trouble.height + 16
        Label {
            id: trouble
            x: 14
            y: 8
            width: root.width - x - 14
            text: Network.error
            color: Colors.red
            wrapMode: Text.Wrap
            font.pixelSize: root.panel.letters
        }
    }
    // Saved VPN and WireGuard profiles. Only the first has a key; the arrows reach the rest.
    Repeater {
        model: Network.status.vpns ?? []
        RibbonRow {
            required property var modelData
            required property int index
            panel: root.panel
            key: index === 0 ? "v" : ""
            icon: "shield"
            words: modelData.name
            about: modelData.active ? Tr.t("state.on") : Tr.t("state.off")
            live: !!modelData.active
            enabled: !Network.busy
            onUsed: Network.run({
                action: "vpn",
                path: modelData.path,
                active: modelData.active,
                enabled: !modelData.active
            })
        }
    }
    Repeater {
        model: Network.status.networks ?? []
        Column {
            id: one
            required property var modelData
            required property int index
            readonly property bool asks: root.asking?.ssid === modelData.ssid
            width: root.width
            spacing: 2
            RibbonRow {
                id: row
                panel: root.panel
                key: one.index < 9 ? String(one.index + 1) : ""
                icon: one.modelData.strength > 66 ? "wifi" : one.modelData.strength > 33 ? "wifi-2" : "wifi-1"
                live: one.modelData.active
                words: one.modelData.ssid
                about: root.tried?.ssid === one.modelData.ssid && Network.busy && Network.doing === "connect" ? Tr.t("state.connecting") : one.modelData.strength + " %" + (one.modelData.security === "open" && !one.modelData.active ? ", " + Tr.t("network.open") : "")
                enabled: !Network.busy
                drops: one.modelData.active && root.wifi !== null
                onDropped: Network.run({
                    action: "disconnect",
                    path: root.wifi.path
                })
                onUsed: {
                    if (one.modelData.active)
                        return;
                    // A saved one joins at once; a new one with a lock fails with a word about its
                    // password, and that opens the field below it.
                    root.tried = one.modelData;
                    Network.run({
                        action: "connect",
                        network: one.modelData
                    });
                }
            }
            RibbonField {
                id: secret
                visible: one.asks
                panel: root.panel
                password: true
                placeholder: Tr.t("network.password")
                onVisibleChanged: if (visible)
                    focusInput()
                onAccepted: {
                    Network.run({
                        action: "connect",
                        network: one.modelData,
                        password: text
                    });
                    text = "";
                    root.done();
                }
            }
        }
    }
    RibbonRow {
        panel: root.panel
        visible: Network.status.wifi === true && !Network.busy && (Network.status.networks ?? []).length === 0
        told: true
        words: Tr.t("network.empty")
    }
    RibbonRow {
        panel: root.panel
        key: "s"
        icon: "rotate"
        words: Network.busy && Network.doing === "scan" ? Tr.t("network.scanning") : Tr.t("network.scan")
        visible: Network.status.wifi === true
        enabled: !Network.busy
        onUsed: root.scan()
    }
}
