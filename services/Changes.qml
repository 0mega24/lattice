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
    // The piece of the ribbon that shows a change of that kind itself.
    readonly property var pieces: ({
            network: "network",
            bluetooth: "bluetooth",
            power: "battery",
            output: "levels",
            switches: "switches"
        })
    function tell(kind, icon, name, about, tone) {
        if (settled && !ShellState.tells(pieces[kind]) && Config.islandNews.includes(kind))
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
                root.tell("network", root.link ? Network.wired ? "plug" : "wifi" : "wifi-off", root.link || Tr.t("told.offline"), root.link ? Tr.t("state.connected") : "");
            else if (root.tunnel !== root.toldTunnel)
                root.tell("network", "shield", root.tunnel || root.toldTunnel, root.tunnel ? Tr.t("told.vpnOn") : Tr.t("told.vpnOff"));
            root.toldLink = root.link;
            root.toldTunnel = root.tunnel;
        }
    }

    Instantiator {
        model: Bluetooth.devices
        delegate: QtObject {
            required property var modelData
            readonly property bool here: modelData.connected
            // A try that came to nothing. The row of the device says no more than before, so this always tells it.
            readonly property bool pairing: modelData.pairing
            readonly property bool joining: modelData.state === BluetoothDeviceState.Connecting
            onPairingChanged: if (!pairing && !modelData.paired)
                ShellState.tell("bluetooth", modelData.name, Tr.t("told.notPaired"), "")
            onJoiningChanged: if (!joining && modelData.state === BluetoothDeviceState.Disconnected)
                ShellState.tell("bluetooth", modelData.name, Tr.t("told.notConnected"), "")
            onHereChanged: root.tell("bluetooth", "bluetooth", modelData.name, here ? Tr.t("state.connected") : Tr.t("state.disconnected"))
        }
    }

    readonly property var battery: UPower.displayDevice
    readonly property bool portable: battery.isPresent && battery.isLaptopBattery
    readonly property int charge: Math.round(battery.percentage * 100)
    readonly property bool unplugged: UPower.onBattery
    readonly property bool low: portable && unplugged && charge <= Config.batteryLow
    onUnpluggedChanged: if (portable)
        tell("power", "battery", unplugged ? Tr.t("told.onBattery") : Tr.t("told.charging"), charge + " %", unplugged ? "" : Colors.green)
    onLowChanged: if (low)
        tell("power", "battery", Tr.t("told.batteryLow"), charge + " %", Colors.red)
    readonly property int profile: PowerProfiles.profile
    onProfileChanged: tell("power", "activity", profile === PowerProfile.PowerSaver ? Tr.t("profile.Saver") : profile === PowerProfile.Performance ? Tr.t("profile.Performance") : Tr.t("profile.Balanced"), "")

    readonly property string output: Audio.nameOf(Audio.sink)
    onOutputChanged: if (output)
        tell("output", "volume", output, Tr.t("told.output"))

    readonly property bool recording: Recorder.recording
    // The bar shows that it runs, and the card what came out of it.
    onRecordingChanged: if (recording ? !ShellState.inBar("recording") : !(Config.captureCard > 0))
        tell("recording", "record", recording ? Tr.t("told.recording") : Tr.t("told.recorded"), "")

    readonly property bool quiet: Config.doNotDisturb
    readonly property bool night: Config.nightLight
    readonly property bool awake: ShellState.caffeine
    onQuietChanged: tell("switches", quiet ? "bell-off" : "bell", Tr.t("switch.quiet"), quiet ? Tr.t("state.on") : Tr.t("state.off"))
    onNightChanged: tell("switches", "moon", Tr.t("switch.night"), night ? Tr.t("state.on") : Tr.t("state.off"))
    onAwakeChanged: {
        tell("switches", "coffee", Tr.t("switch.awake"), awake ? Tr.t("state.on") : Tr.t("state.off"));
        if (held !== undefined && held !== awake)
            Shale.run(["wm", "--stay-awake", awake ? "on" : "off"]);
    }
    // Shale holds it itself, also over a restart of the shell, and a key bind can turn it on. An older one says nothing of it.
    readonly property var held: Shale.session.stay_awake
    onHeldChanged: if (held !== undefined)
        ShellState.caffeine = held

    readonly property string layout: Shale.keyboard?.layouts.length > 1 ? Shale.keyboard.layout : ""
    readonly property bool capitals: Shale.keyboard?.capslock ?? false
    onLayoutChanged: if (layout)
        tell("keyboard", "keyboard", layout, "")
    onCapitalsChanged: tell("keyboard", "keyboard", Tr.t("told.capslock"), capitals ? Tr.t("state.on") : Tr.t("state.off"))
}
