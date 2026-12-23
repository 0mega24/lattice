pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.services
import qs.components

Panel {
    id: root
    crumb: "controls"
    title: "network"
    implicitWidth: Theme.panelNarrow + 60
    keys: ((Network.status.networks ?? []).length ? [["1-9", "connect"]] : []).concat([["r", "radio"], ["s", "scan"]]).concat((Network.status.vpns ?? []).length ? [["v", "vpn"]] : []).concat([["⌫", "back"]])
    // The network waiting for a password, if any.
    property var tried: null
    readonly property var asking: tried && Network.error.toLowerCase().includes("password") ? tried : null
    Component.onCompleted: {
        if (Network.status.wifi)
            Network.run({
                action: "scan"
            });
    }

    Entry {
        key: "r"
        icon: Network.status.wifi ? "wifi" : "wifi-off"
        label: "Wi-Fi radio"
        chip: Network.status.wifi ? 1 : 0
        enabled: Network.status.hasWifi === true && !Network.busy
        onActivated: Network.run({
            action: "radio",
            enabled: !Network.status.wifi
        })
    }
    Entry {
        key: "s"
        icon: "rotate"
        label: Network.busy ? "working…" : "Scan again"
        enabled: Network.status.wifi === true && !Network.busy
        onActivated: Network.run({
            action: "scan"
        })
    }
    Label {
        visible: Network.error !== ""
        Layout.fillWidth: true
        Layout.leftMargin: 10
        text: Network.error
        color: Colors.red
        wrapMode: Text.Wrap
        font.pixelSize: Theme.textSmall
    }
    // Saved VPN and WireGuard profiles. Only the first has a key; arrows reach the rest.
    Repeater {
        model: Network.status.vpns ?? []
        Entry {
            required property var modelData
            required property int index
            key: index === 0 ? "v" : ""
            icon: "shield"
            label: modelData.name
            chip: modelData.active ? 1 : 0
            enabled: !Network.busy
            onActivated: Network.run({
                action: "vpn",
                path: modelData.path,
                active: modelData.active,
                enabled: !modelData.active
            })
        }
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        implicitHeight: 1
        color: Colors.rule
    }
    Repeater {
        model: (Network.status.networks ?? []).slice(0, 9)
        Entry {
            required property var modelData
            required property int index
            key: String(index + 1)
            icon: "wifi"
            label: modelData.ssid
            value: modelData.active ? "connected" : (modelData.security === "open" ? "open · " : "") + modelData.strength + "%"
            valueColor: modelData.active ? Colors.green : Colors.dim
            selected: modelData.active
            enabled: !Network.busy
            onActivated: {
                if (modelData.active)
                    return;
                // Saved networks connect directly; a new secured one fails
                // with a password error, which opens the field below.
                root.tried = modelData;
                Network.run({
                    action: "connect",
                    network: modelData
                });
            }
        }
    }
    ColumnLayout {
        visible: root.asking !== null
        Layout.fillWidth: true
        Layout.margins: 6
        spacing: 6
        Label {
            text: "Password for " + (root.asking?.ssid ?? "")
            color: Colors.dim
            font.pixelSize: Theme.textSmall
        }
        Field {
            id: password
            Layout.fillWidth: true
            password: true
            placeholder: "password"
            onVisibleChanged: if (visible)
                focusInput()
            onAccepted: {
                Network.run({
                    action: "connect",
                    network: root.asking,
                    password: text
                });
                text = "";
                root.tried = null;
            }
        }
    }
}
