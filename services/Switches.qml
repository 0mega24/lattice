pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.config
import qs.theme

// What the status slices of the bar and the controls show: the switches, and what has a section of its own.
Singleton {
    id: root
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging || battery?.state === UPowerDeviceState.FullyCharged
    readonly property real charge: battery?.percentage ?? 0
    readonly property color chargeTone: charging ? Colors.green : charge * 100 < Config.batteryLow ? Colors.red : Colors.ink

    // Every icon there is, by name: its key and icon, whether it works or is on, and what a press does. One with a sheet
    // opens that. `tone` is its colour in the bar, `figure` and `more` what stands beside it there, `there` whether it can be used.
    readonly property var all: ({
            record: {
                key: "x",
                icon: "record",
                on: true,
                fill: Colors.red,
                act: () => Recorder.stop()
            },
            quiet: {
                key: "d",
                icon: "bell-off",
                on: Config.doNotDisturb,
                act: () => Config.doNotDisturb = !Config.doNotDisturb
            },
            night: {
                key: "n",
                icon: "moon",
                on: Config.nightLight,
                there: NightLight.available,
                act: () => Config.nightLight = !Config.nightLight
            },
            awake: {
                key: "c",
                icon: "coffee",
                on: ShellState.caffeine,
                act: () => ShellState.caffeine = !ShellState.caffeine
            },
            mode: {
                key: "t",
                icon: "contrast",
                on: Config.mode === "light",
                act: () => Config.mode = Config.mode === "light" ? "dark" : "light"
            },
            // power-profiles-daemon: saver, balanced, performance in turn.
            profile: {
                key: "o",
                icon: "activity",
                on: PowerProfiles.profile !== PowerProfile.Balanced,
                there: Extras.hasPowerProfiles,
                act: () => {
                    const order = [PowerProfile.PowerSaver, PowerProfile.Balanced].concat(PowerProfiles.hasPerformanceProfile ? [PowerProfile.Performance] : []);
                    PowerProfiles.profile = order[(order.indexOf(PowerProfiles.profile) + 1) % order.length];
                }
            },
            keyboard: {
                key: "i",
                icon: "keyboard",
                on: Extras.keyboard,
                there: Extras.hasWtype,
                act: () => Extras.keyboard = !Extras.keyboard
            },
            lock: {
                key: "L",
                icon: "lock",
                act: () => {
                    ShellState.close();
                    Session.lock();
                }
            },
            keys: {
                key: "?",
                icon: "command",
                act: () => ShellState.go("keys")
            },
            settings: {
                key: ",",
                icon: "settings",
                act: () => {
                    ShellState.settingsTab = 0;
                    ShellState.go("settings");
                }
            },
            power: {
                key: "p",
                icon: "power",
                act: () => ShellState.go("session")
            },
            network: {
                key: "w",
                icon: Network.wired ? "plug" : Network.status.wifi && Network.primary ? "wifi" : "wifi-off",
                on: Network.primary !== null,
                tone: Network.primary ? Colors.ink : Colors.faint,
                more: Network.vpn ? ["shield-check", Colors.accent] : null,
                sheet: true
            },
            bluetooth: {
                key: "b",
                icon: "bluetooth",
                on: Bt.enabled,
                sheet: true
            },
            source: {
                key: "u",
                icon: /head|ear|bud|bluez/i.test((Audio.sink?.name ?? "") + (Audio.sink?.description ?? "")) ? "headphones" : "speaker",
                on: Audio.sink !== null,
                sheet: true
            },
            levels: {
                key: "a",
                icon: Audio.muted ? "volume-x" : "volume",
                on: !Audio.muted,
                tone: Audio.muted ? Colors.faint : Colors.ink,
                figure: Audio.volume,
                more: Audio.micMuted ? ["mic-off", Colors.yellow] : null,
                sheet: true
            },
            battery: {
                key: "y",
                icon: "battery",
                on: true,
                tone: chargeTone,
                figure: Math.round(charge * 100),
                there: hasBattery,
                sheet: true
            }
        })
}
