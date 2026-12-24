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
    spacing: panel.gap
    // The values stand below each other, cut at one place.
    readonly property real cut: Math.max(0, ...[...children].map(c => c.ends ?? 0))
    readonly property real wish: Math.max(0, ...[...children].map(c => c.wish ?? 0))
    // The password gives the keys back to the panel.
    signal done
    // The network that waits for a password, if any.
    property var tried: null
    readonly property var asking: tried && Network.error.toLowerCase().includes("password") ? tried : null
    readonly property var wifi: Network.connections.find(c => c.type === "802-11-wireless") ?? null
    function scan() {
        if (Network.status.wifi)
            Network.run({
                action: "scan"
            });
    }
    Component.onCompleted: scan()

    ControlPack {
        panel: root.panel
        ControlRow {
            panel: root.panel
            key: "r"
            icon: "wifi"
            words: "Wi-Fi"
            about: Network.status.wifi ? "on" : "off"
            live: Network.status.wifi === true
            enabled: Network.status.hasWifi === true && !Network.busy
            onUsed: Network.run({
                action: "radio",
                enabled: !Network.status.wifi
            })
        }
        ControlRow {
            panel: root.panel
            key: "s"
            icon: "rotate"
            words: Network.busy ? "Working" : "Scan"
            enabled: Network.status.wifi === true && !Network.busy
            onUsed: root.scan()
        }
    }
    Item {
        visible: trouble.text !== ""
        width: root.width
        height: trouble.height + 16
        Piece {
            width: parent.width + root.panel.past
            height: parent.height
            radius: Theme.radiusBar
            color: Colors.glass
        }
        Label {
            id: trouble
            x: root.panel.fold + 2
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
        ControlRow {
            cut: root.cut
            required property var modelData
            required property int index
            panel: root.panel
            key: index === 0 ? "v" : ""
            icon: "shield"
            words: modelData.name
            about: modelData.active ? "on" : "off"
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
            readonly property real ends: row.ends
            readonly property real wish: Math.max(row.wish, asks ? 260 : 0)
            readonly property bool asks: root.asking?.ssid === modelData.ssid
            width: root.width
            spacing: root.panel.gap
            ControlRow {
                id: row
                cut: root.cut
                panel: root.panel
                key: one.index < 9 ? String(one.index + 1) : ""
                icon: one.modelData.active ? "check" : one.modelData.security === "open" ? "" : "lock"
                live: one.modelData.active
                words: one.modelData.ssid
                about: one.modelData.strength + " %"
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
                id: secret
                visible: one.asks
                width: root.width - 4
                password: true
                placeholder: "password"
                color: Colors.glass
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
