pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The networks and tunnels. A click joins one; on the one in use, or `x`, it leaves it.
Column {
    id: root
    spacing: 2
    property int letters
    // The password goes back to the keys of the panel.
    signal done
    // The network that waits for a password, if any.
    property var tried: null
    readonly property var asking: tried && Network.error.toLowerCase().includes("password") ? tried : null
    readonly property var wifi: Network.connections.find(c => c.type === "802-11-wireless") ?? null
    Component.onCompleted: if (Network.status.wifi)
        Network.run({
            action: "scan"
        })

    ControlRow {
        key: "s"
        letters: root.letters
        icon: "rotate"
        words: Network.busy ? "Working" : "Scan again"
        enabled: Network.status.wifi === true && !Network.busy
        onUsed: Network.run({
            action: "scan"
        })
    }
    Label {
        visible: text !== ""
        x: 40
        width: parent.width - 52
        text: Network.error
        color: Colors.red
        wrapMode: Text.Wrap
        font.pixelSize: root.letters
    }
    // Saved VPN and WireGuard profiles. Only the first has a key; the arrows reach the rest.
    Repeater {
        model: Network.status.vpns ?? []
        ControlRow {
            required property var modelData
            required property int index
            key: index === 0 ? "v" : ""
            letters: root.letters
            icon: modelData.active ? "shield-check" : "shield"
            words: modelData.name
            about: modelData.active ? "on" : "VPN"
            on: !!modelData.active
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
            ControlRow {
                key: one.index < 9 ? String(one.index + 1) : ""
                letters: root.letters
                icon: "wifi"
                words: one.modelData.ssid
                about: one.modelData.active ? "connected" : (one.modelData.security === "open" ? "open  " : "") + one.modelData.strength + " %"
                on: one.modelData.active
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
            Field {
                visible: one.asks
                x: 40
                width: parent.width - 48
                password: true
                placeholder: "password"
                color: Colors.alpha(Colors.glassInk, 0.1)
                border.width: 0
                onVisibleChanged: if (visible)
                    focusInput()
                onAccepted: {
                    Network.run({
                        action: "connect",
                        network: one.modelData,
                        password: text
                    });
                    text = "";
                    root.tried = null;
                    root.done();
                }
            }
        }
    }
}
