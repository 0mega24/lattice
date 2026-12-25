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
    readonly property string lasts: percent > 99 && charging ? Tr.t("battery.full") : seconds > 0 ? Tr.t(charging ? "battery.toFull" : "battery.left", {
        h: Math.floor(seconds / 3600),
        m: Math.floor(seconds / 60) % 60
    }) : charging ? Tr.t("battery.charging") : Tr.t("battery.discharging")
    readonly property var latest: Notifs.history[0] ?? null
    readonly property string joined: (Bt.adapter?.devices.values ?? []).filter(d => d.connected).map(d => d.name || d.address).join(", ")
    readonly property string lit: Config.controls.filter(n => all_[n]?.on && !all_[n].sheet).map(n => all_[n].title.toLowerCase()).join(", ")
    // `lit` reads the switches, and one of the pieces tells `lit`: so the two are put together after.
    readonly property var all: Object.assign({}, all_, {
        switches: {
            key: "S",
            icon: "sliders",
            title: Tr.t("ribbon.switches"),
            about: lit || Tr.t("ribbon.switches.none"),
            sheet: true
        }
    })

    // Every thing there is, by name: its key and icon, its name, what there is to say about it, whether it is on, and what a press does. One
    // with a sheet is a piece of the ribbon and opens there. `tone` is its color, `figure` and `more` what stands beside it in the bar,
    // `flip` the switch in its head, `there` whether it can be used.
    readonly property var all_: ({
            power: {
                key: "p",
                icon: "power",
                title: Tr.t("ribbon.power"),
                about: Tr.t("ribbon.power.about"),
                sheet: true
            },
            notifications: {
                key: "N",
                // Where the switch itself shows, the plain bell.
                icon: Config.doNotDisturb && !ShellState.tells("switches") ? "bell-off" : "bell",
                tone: Notifs.count > 0 && !Config.doNotDisturb ? Colors.glassBright : undefined,
                title: Tr.t("ribbon.notifications"),
                about: latest ? (latest.summary || latest.appName) + (latest.body ? ": " + latest.body.replace(/\s+/g, " ") : "") : Config.doNotDisturb ? Tr.t("ribbon.notifications.silent") : Tr.t("ribbon.notifications.none"),
                figure: Notifs.count > 0 ? Notifs.count : "",
                sheet: true
            },
            battery: {
                key: "y",
                icon: "battery",
                title: Tr.t("ribbon.battery"),
                about: lasts,
                tone: charging || charge * 100 < Config.batteryLow ? chargeTone : undefined,
                figure: percent,
                there: hasBattery,
                sheet: true
            },
            levels: {
                key: "a",
                icon: Audio.muted ? "volume-x" : "volume",
                title: Tr.t("ribbon.sound"),
                about: Audio.muted ? Tr.t("ribbon.sound.muted") : Audio.nameOf(Audio.sink) || Tr.t("ribbon.sound.none"),
                tone: Audio.muted ? Colors.glassFaint : undefined,
                figure: Audio.volume,
                more: Audio.micMuted ? ["mic-off", Colors.yellow] : null,
                sheet: true
            },
            bluetooth: {
                key: "b",
                icon: "bluetooth",
                title: Tr.t("ribbon.bluetooth"),
                about: Bt.adapter ? Bt.enabled ? joined || Tr.t("state.on") : Tr.t("state.off") : Tr.t("ribbon.bluetooth.none"),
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
                title: Network.wired ? Tr.t("ribbon.network") : Tr.t("ribbon.wifi"),
                about: Network.primary?.name ?? (Network.status.wifi ? Tr.t("state.notConnected") : Tr.t("state.off")),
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
                title: Tr.t("ribbon.codes"),
                about: !Authix.initialized ? Tr.t("ribbon.codes.none") : Authix.locked ? Tr.t("state.locked") : Tr.t("count.accounts", {
                    n: Authix.accountCount
                }),
                there: Authix.available,
                sheet: true
            },
            tray: {
                key: "z",
                icon: "layers",
                title: Tr.t("ribbon.tray"),
                about: SystemTray.items.values.map(i => i.title || i.id).join(", "),
                there: SystemTray.items.values.length > 0,
                sheet: true
            },
            record: {
                // Not x: that takes a row away.
                key: "f",
                icon: "record",
                title: Tr.t("switch.record"),
                about: Recorder.recording ? Tr.t("switch.record.stop") : Tr.t("switch.record.about"),
                on: Recorder.recording,
                // The bar has the button that stops it.
                there: !Recorder.recording || !ShellState.inBar("recording"),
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
                title: Tr.t("switch.quiet"),
                about: Tr.t("switch.quiet.about"),
                on: Config.doNotDisturb,
                act: () => Config.doNotDisturb = !Config.doNotDisturb
            },
            night: {
                key: "n",
                icon: "moon",
                title: Tr.t("switch.night"),
                about: Config.nightLightTemp + " K",
                on: Config.nightLight,
                there: NightLight.available,
                act: () => Config.nightLight = !Config.nightLight
            },
            awake: {
                key: "c",
                icon: "coffee",
                title: Tr.t("switch.awake"),
                // A film, say, does it too, for as long as it runs.
                about: Shale.session.held_awake && !ShellState.caffeine ? Tr.t("switch.awake.held") : Tr.t("switch.awake.about"),
                on: ShellState.caffeine,
                act: () => ShellState.caffeine = !ShellState.caffeine
            },
            mode: {
                key: "t",
                icon: "contrast",
                title: Tr.t("switch.light"),
                about: Tr.t("switch.light.about"),
                on: Config.mode === "light",
                act: () => Config.mode = Config.mode === "light" ? "dark" : "light"
            },
            // power-profiles-daemon: saver, balanced, performance in turn.
            profile: {
                key: "o",
                icon: "activity",
                title: Tr.t("switch.profile"),
                about: PowerProfiles.profile === PowerProfile.PowerSaver ? Tr.t("profile.saver") : PowerProfiles.profile === PowerProfile.Performance ? Tr.t("profile.performance") : Tr.t("profile.balanced"),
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
                title: Tr.t("switch.keyboard"),
                about: Tr.t("switch.keyboard.about"),
                on: Extras.keyboard,
                there: Extras.hasWtype,
                act: () => Extras.keyboard = !Extras.keyboard
            },
            layout: {
                key: "g",
                icon: "keyboard",
                title: Tr.t("switch.layout"),
                about: Shale.keyboard?.layout ?? "",
                there: Shale.keyboard?.layouts.length > 1,
                act: () => Shale.run(["wm", "--keyboard-layout", "next"])
            },
            dock: {
                key: "D",
                icon: "app-window",
                title: Tr.t("switch.dock"),
                about: Tr.t("switch.dock.about"),
                on: Config.dock,
                act: () => Config.dock = !Config.dock
            },
            lyrics: {
                key: "Y",
                icon: "music",
                title: Tr.t("switch.lyrics"),
                about: Tr.t("switch.lyrics.about"),
                on: Config.lyrics,
                act: () => Config.lyrics = !Config.lyrics
            },
            lock: {
                key: "L",
                icon: "lock",
                title: Tr.t("switch.lock"),
                act: () => Session.lock()
            },
            keys: {
                key: "?",
                icon: "command",
                title: Tr.t("switch.keys"),
                act: () => ShellState.go("keys")
            },
            settings: {
                key: ",",
                icon: "settings",
                title: Tr.t("switch.settings"),
                act: () => {
                    ShellState.settingsTab = 0;
                    ShellState.go("settings");
                }
            }
        })
}
