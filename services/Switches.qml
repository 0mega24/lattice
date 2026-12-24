pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import qs.config
import qs.theme

// What the slices of the bar and the ribbon show: the switches, and what has a piece of its own.
Singleton {
    id: root
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging || battery?.state === UPowerDeviceState.FullyCharged
    readonly property real charge: battery?.percentage ?? 0
    readonly property color chargeTone: charging ? Colors.green : charge * 100 < Config.batteryLow ? Colors.red : Colors.ink

    // A point for each change, no clock of its own.
    readonly property int percent: Math.round(charge * 100)
    onPercentChanged: {
        const now = Date.now();
        if (hasBattery && Store.ready && percent > 0)
            Store.batteryLog = Store.batteryLog.filter(p => now - p[0] < 86400000).slice(-400).concat([[now, percent]]);
    }
    readonly property real seconds: charging ? battery?.timeToFull ?? 0 : battery?.timeToEmpty ?? 0
    readonly property string lasts: percent > 99 && charging ? "full" : seconds > 0 ? Math.floor(seconds / 3600) + " h " + Math.floor(seconds / 60) % 60 + " min " + (charging ? "to full" : "left") : charging ? "charging" : "on battery"
    readonly property var latest: Notifs.history[0] ?? null
    readonly property string joined: (Bt.adapter?.devices.values ?? []).filter(d => d.connected).map(d => d.name || d.address).join(", ")
    readonly property string lit: Config.controls.filter(n => all_[n]?.on && !all_[n].sheet).map(n => all_[n].title.toLowerCase()).join(", ")
    // `lit` reads the switches, and one of the pieces tells `lit`: so the two are put together after.
    readonly property var all: Object.assign({}, all_, {
        switches: {
            key: "S",
            icon: "sliders",
            title: "Switches",
            about: lit || "all off",
            sheet: true
        }
    })

    // Every thing there is, by name: its key and icon, its name, what there is to say about it, whether it is on, and what a press does. One
    // with a sheet is a piece of the ribbon and opens there. `tone` is its colour, `figure` and `more` what stands beside it in the bar,
    // `level` where it is cut, `flip` the switch in its head, `there` whether it can be used.
    readonly property var all_: ({
            power: {
                key: "p",
                icon: "power",
                title: "Leave",
                about: "lock, sleep, restart",
                sheet: true
            },
            notifications: {
                key: "N",
                icon: Config.doNotDisturb ? "bell-off" : "bell",
                tone: Notifs.count > 0 && !Config.doNotDisturb ? Colors.glassBright : undefined,
                title: "Messages",
                about: latest ? (latest.summary || latest.appName) + (latest.body ? ": " + latest.body.replace(/\s+/g, " ") : "") : Config.doNotDisturb ? "quiet" : "nothing new",
                figure: Notifs.count > 0 ? Notifs.count : "",
                sheet: true
            },
            battery: {
                key: "y",
                icon: "battery",
                title: "Battery",
                about: lasts,
                tone: charging || charge * 100 < Config.batteryLow ? chargeTone : undefined,
                figure: percent,
                level: charge,
                there: hasBattery,
                sheet: true
            },
            levels: {
                key: "a",
                icon: Audio.muted ? "volume-x" : "volume",
                title: "Sound",
                about: Audio.muted ? "muted" : Audio.sink?.description || Audio.sink?.name || "no output",
                tone: Audio.muted ? Colors.glassFaint : undefined,
                figure: Audio.volume,
                level: Audio.volume / 100,
                more: Audio.micMuted ? ["mic-off", Colors.yellow] : null,
                sheet: true
            },
            bluetooth: {
                key: "b",
                icon: "bluetooth",
                title: "Bluetooth",
                about: Bt.adapter ? Bt.enabled ? joined || "on" : "off" : "no adapter",
                tone: Bt.enabled ? undefined : Colors.glassFaint,
                flip: {
                    on: Bt.enabled,
                    can: Bt.adapter !== null && !Bt.pending,
                    act: () => Bt.toggle()
                },
                sheet: true
            },
            network: {
                key: "w",
                icon: Network.wired ? "plug" : Network.status.wifi && Network.primary ? "wifi" : "wifi-off",
                title: Network.wired ? "Network" : "Wi-Fi",
                about: Network.primary?.name ?? (Network.status.wifi ? "not connected" : "off"),
                tone: Network.primary ? undefined : Colors.glassFaint,
                more: Network.vpn ? ["shield-check", Colors.glassBright] : null,
                flip: Network.status.hasWifi === true ? {
                    on: Network.status.wifi === true,
                    can: !Network.busy,
                    act: () => Network.run({
                            action: "radio",
                            enabled: !Network.status.wifi
                        })
                } : undefined,
                sheet: true
            },
            authix: {
                key: "A",
                icon: "shield",
                tone: Authix.initialized && !Authix.locked ? Colors.glassBright : undefined,
                title: "Codes",
                about: !Authix.initialized ? "no vault yet" : Authix.locked ? "locked" : Authix.accountCount + " accounts",
                there: Authix.available,
                sheet: true
            },
            tray: {
                key: "z",
                icon: "layers",
                title: "Background",
                about: SystemTray.items.values.map(i => i.title || i.id).join(", "),
                there: SystemTray.items.values.length > 0,
                sheet: true
            },
            record: {
                key: "x",
                icon: "record",
                title: "Record",
                about: Recorder.recording ? "stop it" : "the screen or an area",
                on: Recorder.recording,
                act: () => {
                    if (Recorder.recording)
                        return Recorder.stop();
                    ShellState.close();
                    Quickshell.execDetached([Config.ctl, "screenshot", "record"]);
                }
            },
            quiet: {
                key: "d",
                icon: "bell-off",
                title: "Quiet",
                about: "messages wait in the list",
                on: Config.doNotDisturb,
                act: () => Config.doNotDisturb = !Config.doNotDisturb
            },
            night: {
                key: "n",
                icon: "moon",
                title: "Warm light",
                about: Config.nightLightTemp + " K",
                on: Config.nightLight,
                there: NightLight.available,
                act: () => Config.nightLight = !Config.nightLight
            },
            awake: {
                key: "c",
                icon: "coffee",
                title: "Stay awake",
                about: "no lock, no sleep",
                on: ShellState.caffeine,
                act: () => ShellState.caffeine = !ShellState.caffeine
            },
            mode: {
                key: "t",
                icon: "contrast",
                title: "Light look",
                about: "bright glass, dark words",
                on: Config.mode === "light",
                act: () => Config.mode = Config.mode === "light" ? "dark" : "light"
            },
            // power-profiles-daemon: saver, balanced, performance in turn.
            profile: {
                key: "o",
                icon: "activity",
                title: "Power profile",
                about: PowerProfiles.profile === PowerProfile.PowerSaver ? "saver" : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced",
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
                title: "Screen keys",
                about: "at the bottom",
                on: Extras.keyboard,
                there: Extras.hasWtype,
                act: () => Extras.keyboard = !Extras.keyboard
            },
            dock: {
                key: "D",
                icon: "app-window",
                title: "Dock",
                about: "comes at the edge",
                on: Config.dock,
                act: () => Config.dock = !Config.dock
            },
            lyrics: {
                key: "Y",
                icon: "music",
                title: "Lyrics",
                about: "in the island",
                on: Config.lyrics,
                act: () => Config.lyrics = !Config.lyrics
            },
            lock: {
                key: "L",
                icon: "lock",
                title: "Lock",
                act: () => Session.lock()
            },
            keys: {
                key: "?",
                icon: "command",
                title: "All keys",
                act: () => ShellState.go("keys")
            },
            settings: {
                key: ",",
                icon: "settings",
                title: "Settings",
                act: () => {
                    ShellState.settingsTab = 0;
                    ShellState.go("settings");
                }
            }
        })
}
