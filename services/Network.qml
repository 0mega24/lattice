pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import Quickshell.Networking

Singleton {
    id: root
    property var status: ({
            available: false,
            wifi: false,
            connections: [],
            networks: []
        })
    property string error: ""
    // The last try to join wants a password, or another one.
    property bool locked: false
    // What runs now: scan, connect, disconnect, radio, vpn.
    property string doing: ""
    property string lastStatus: ""
    readonly property bool busy: action.running
    property string pending: ""
    // Only user-facing links; hides loopback, docker/virtual bridges, etc.
    readonly property var connections: (status.connections ?? []).filter(c => ["802-11-wireless", "802-3-ethernet", "vpn", "wireguard", "gsm", "bluetooth"].includes(c.type))
    // The link that carries traffic: Ethernet or Wi-Fi before tunnels.
    readonly property var primary: connections.find(c => c.type === "802-3-ethernet") ?? connections.find(c => c.type === "802-11-wireless") ?? connections.find(c => !isTunnel(c.type)) ?? null
    readonly property var vpn: connections.find(c => isTunnel(c.type)) ?? null
    function isTunnel(type) {
        return type === "vpn" || type === "wireguard";
    }
    readonly property bool wired: primary?.type === "802-3-ethernet"
    readonly property var activeNetwork: status.networks?.find(n => n.active) ?? null
    readonly property int strength: joined ? Math.round(joined.signalStrength * 100) : activeNetwork?.strength ?? 0
    readonly property string label: primary ? primary.name : status.wifi ? Tr.t("network.disconnected") : Tr.t("network.wifiOff")
    readonly property string icon: {
        if (wired)
            return "󰈀";
        if (!primary)
            return status.wifi ? "󰤯" : "󰤮";
        if (primary.type !== "802-11-wireless")
            return typeIcon(primary.type);
        return strength > 75 ? "󰤨" : strength > 50 ? "󰤥" : strength > 25 ? "󰤢" : "󰤟";
    }
    // Icon for a connection type: Wi-Fi uses signal strength.
    function typeIcon(type, signal) {
        if (type === "802-3-ethernet")
            return "󰈀";
        if (isTunnel(type))
            return "󰖂";
        if (type === "gsm")
            return "󰒢";
        if (type === "bluetooth")
            return "󰂱";
        return strengthIcon(signal ?? strength);
    }
    function strengthIcon(s) {
        return s > 75 ? "󰤨" : s > 50 ? "󰤥" : s > 25 ? "󰤢" : "󰤟";
    }

    property bool stale: false
    function refresh() {
        // A change during a read needs one more read.
        stale = poll.running;
        poll.running = true;
    }
    // One read for the burst of changes that a new connection makes.
    Timer {
        id: settle
        interval: 150
        onTriggered: root.refresh()
    }
    Child {
        id: monitor
        running: true
        run: ["nmcli", "monitor"]
        stdout: SplitParser {
            onRead: settle.restart()
        }
        onExited: retry.start()
    }
    // NetworkManager restarted, or nmcli is missing.
    Timer {
        id: retry
        interval: 30000
        onTriggered: {
            root.refresh();
            monitor.running = true;
        }
    }
    Connections {
        target: Clock
        function onWoke() {
            settle.restart();
        }
    }
    // The signal of the network in use, and networks that come and go.
    readonly property var radio: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var joined: radio?.networks.values.find(n => n.connected) ?? null
    readonly property int known: radio?.networks.values.length ?? 0
    onKnownChanged: settle.restart()
    function run(request) {
        if (busy)
            return;
        error = "";
        locked = false;
        doing = request.action;
        pending = JSON.stringify(request) + "\n";
        action.running = true;
    }
    Process {
        id: poll
        command: [Config.ctl, "run", "network", "status"]
        running: true
        onExited: if (root.stale)
            root.refresh()
        stdout: StdioCollector {
            onStreamFinished: {
                // Unchanged status: keep the old object so bindings stay put.
                if (text === root.lastStatus)
                    return;
                try {
                    root.status = JSON.parse(text);
                    root.lastStatus = text;
                } catch (e) {
                    root.error = Tr.t("network.unread");
                }
            }
        }
    }
    Process {
        id: action
        command: [Config.ctl, "run", "network", "action"]
        stdinEnabled: true
        onStarted: {
            write(root.pending);
            root.pending = "";
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const error = JSON.parse(text).error || "";
                    root.locked = /password/i.test(error);
                    root.error = Tr.said(error);
                } catch (e) {
                    root.error = Tr.t("network.failed");
                }
                root.refresh();
            }
        }
    }
}
