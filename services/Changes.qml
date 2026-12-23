pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import qs.config
import qs.theme

// Small changes of state, told in the island. Config.islandNews has the kinds that are told.
Singleton {
    id: root
    // What the services find while they start is not a change.
    property bool settled: false
    Timer {
        running: true
        interval: 5000
        onTriggered: root.settled = true
    }
    function tell(kind, icon, name, about, tone) {
        if (settled && Config.islandNews.includes(kind))
            ShellState.tell(icon, name, about, tone);
    }

    // A change of network drops the old one first: only where it ends counts.
    readonly property string link: Network.primary?.name ?? ""
    readonly property string tunnel: Network.vpn?.name ?? ""
    property string toldLink: ""
    property string toldTunnel: ""
    onLinkChanged: network.restart()
    onTunnelChanged: network.restart()
    Timer {
        id: network
        interval: 1500
        onTriggered: {
            if (root.link !== root.toldLink)
                root.tell("network", root.link ? Network.wired ? "plug" : "wifi" : "wifi-off", root.link || "Offline", root.link ? "connected" : "");
            else if (root.tunnel !== root.toldTunnel)
                root.tell("network", "shield", root.tunnel || root.toldTunnel, root.tunnel ? "VPN on" : "VPN off");
            root.toldLink = root.link;
            root.toldTunnel = root.tunnel;
        }
    }

    Instantiator {
        model: Bluetooth.devices
        delegate: QtObject {
            required property var modelData
            readonly property bool here: modelData.connected
            onHereChanged: root.tell("bluetooth", "bluetooth", modelData.name, here ? "connected" : "disconnected")
        }
    }

    readonly property var battery: UPower.displayDevice
    readonly property bool portable: battery.isPresent && battery.isLaptopBattery
    readonly property int charge: Math.round(battery.percentage * 100)
    readonly property bool unplugged: UPower.onBattery
    readonly property bool low: portable && unplugged && charge <= Config.batteryLow
    onUnpluggedChanged: if (portable)
        tell("power", "battery", unplugged ? "On battery" : "Charging", charge + " %", unplugged ? "" : Colors.green)
    onLowChanged: if (low)
        tell("power", "battery", "Battery low", charge + " %", Colors.red)
    readonly property int profile: PowerProfiles.profile
    onProfileChanged: tell("power", "activity", profile === PowerProfile.PowerSaver ? "Power saver" : profile === PowerProfile.Performance ? "Performance" : "Balanced", "")

    readonly property string output: Audio.sink?.description || Audio.sink?.name || ""
    onOutputChanged: if (output)
        tell("output", "volume", output, "sound")

    readonly property bool recording: Recorder.recording
    onRecordingChanged: tell("recording", "record", recording ? "Recording" : "Recording stopped", "")

    readonly property bool quiet: Config.doNotDisturb
    readonly property bool night: Config.nightLight
    readonly property bool awake: ShellState.caffeine
    onQuietChanged: tell("switches", quiet ? "bell-off" : "bell", "Do not disturb", quiet ? "on" : "off")
    onNightChanged: tell("switches", "moon", "Night light", night ? "on" : "off")
    onAwakeChanged: tell("switches", "coffee", "Keep awake", awake ? "on" : "off")
}
