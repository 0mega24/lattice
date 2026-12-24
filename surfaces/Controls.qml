pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import qs.components

// The status group of the bar, grown where it stands: it gets longer to the left, for the switches, and slices of glass come out
// below it for what the open icon has. What was in the bar stays at its place with its figures. Group and slices are cut by
// one slant, so both their sides are one line from the bar down and every gap is even.
// It covers the window, so the places are those of the bar.
Item {
    id: root
    // How far it is out of the bar, 0 to 1.
    property real shown: 1
    property Item bar
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property int rowTall: Math.round(Config.controlsHeight * Config.textScale)
    readonly property int fold: Math.round(Config.controlsFold * Config.textScale)
    readonly property real high: (bar?.y ?? 0) + (bar?.groupY ?? 0)

    function mix(a, b, t) {
        return a + (b - a) * t;
    }

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property bool charging: battery?.state === UPowerDeviceState.Charging || battery?.state === UPowerDeviceState.FullyCharged
    readonly property real charge: battery?.percentage ?? 0
    readonly property color chargeTone: charging ? Colors.green : charge * 100 < Config.batteryLow ? Colors.red : Colors.ink

    // Every piece there is, by name: its key and icon, whether it works or is on, and what a press does. One with a sheet
    // opens that. `tone` is its colour in the bar, `figure` and `more` what stands beside it there, `there` whether it can be used.
    readonly property var pieces: ({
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
                tone: Config.doNotDisturb ? Colors.yellow : Colors.ink,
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
                act: () => root.settings(0)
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
                sheet: networkC
            },
            bluetooth: {
                key: "b",
                icon: "bluetooth",
                on: Bt.enabled,
                sheet: bluetoothC
            },
            source: {
                key: "u",
                icon: /head|ear|bud|bluez/i.test((Audio.sink?.name ?? "") + (Audio.sink?.description ?? "")) ? "headphones" : "speaker",
                on: Audio.sink !== null,
                sheet: sourceC
            },
            levels: {
                key: "a",
                icon: Audio.muted ? "volume-x" : "volume",
                on: !Audio.muted,
                tone: Audio.muted ? Colors.faint : Colors.ink,
                figure: Audio.volume,
                more: Audio.micMuted ? ["mic-off", Colors.yellow] : null,
                sheet: levelsC
            },
            battery: {
                key: "y",
                icon: "battery",
                on: true,
                tone: chargeTone,
                figure: Math.round(charge * 100),
                there: hasBattery,
                sheet: batteryC
            }
        })
    // Config.controls lists the pieces by name, in order (data/settings.json).
    readonly property var names: (Recorder.recording ? ["record"] : []).concat(Config.controls.filter(n => pieces[n] && (pieces[n].there ?? true)))
    readonly property string open: names.includes(ShellState.section) && pieces[ShellState.section].sheet ? ShellState.section : names.find(n => pieces[n].sheet) ?? ""
    // Where the keys are: the open piece, or a switch.
    property string at: ""
    Component.onCompleted: at = open
    onOpenChanged: {
        chosen = null;
        at = open;
    }

    // Where each piece is, counted from the right end, which does not move. One that is in the bar is as wide as there. The
    // switches begin at the left side, so what is left over is between them and the rest.
    // It is told as {x, w, at, from, to, more}, without the room that the ends of the group have, so nothing here moves when one more icon
    // comes into the bar. A switch is as wide as the others.
    readonly property var starts: {
        const found = {};
        let x = end - (bar?.statusItem?.width ?? 0);
        const slices = bar?.slices ?? {};
        for (const n in slices) {
            const s = slices[n], turns = pieces[n].sheet === undefined;
            const cut = turns ? s.at - fold / 2 : s.from - 2;
            found[n] = {
                x: x + cut,
                w: turns ? fold : s.w - cut,
                at: s.at - cut,
                from: s.from - cut,
                to: s.to - cut,
                more: s.more - cut
            };
            x += s.w;
        }
        return found;
    }
    // The ground of a piece ends this far inside it.
    readonly property real inset: 4
    readonly property real end: bar?.statusEnd ?? width - Theme.barInset
    readonly property real apart: 12
    readonly property int switches: names.filter(n => !pieces[n].sheet).length
    readonly property real needed: names.reduce((sum, n) => sum + (starts[n]?.w ?? fold), switches ? apart : 0)
    readonly property real wide: Math.min(Math.max(needed, Config.controlsWidth * Config.textScale), end - Theme.barInset)
    readonly property var places: {
        const found = {};
        let x = end;
        for (let i = names.length - 1; i >= 0; i--) {
            const n = names[i], w = starts[n]?.w ?? fold;
            if (i === switches - 1 && names.slice(0, switches).every(n => !pieces[n].sheet))
                x -= apart + wide - needed;
            x -= w;
            const from = starts[n] && pieces[n].sheet ? starts[n].from : (w - 28) / 2;
            found[n] = {
                x,
                w,
                from,
                wide: starts[n] && pieces[n].sheet ? starts[n].to - from : 28
            };
        }
        return found;
    }
    readonly property real reach: mix(end - (bar?.statusItem?.width ?? 0), end - wide, shown)

    readonly property bool band: bar?.band ?? false
    // The sheet begins below the bar, which is taller in monocle.
    readonly property real head: band ? Theme.barHeight + Theme.windowGap - (bar?.groupY ?? 0) : Theme.barGroup
    // The one slant of it all: how far something at this height, from the top of the group, is to the side.
    readonly property real tan: Theme.tanChosen * shown
    function lean(y) {
        return -tan * (y - Theme.barGroup / 2);
    }
    // The solid bar of monocle is the ground there.
    Piece {
        x: root.reach
        y: root.high
        width: root.end - x
        height: Theme.barGroup
        before: root.tan
        radius: Theme.radiusGroup
        color: root.band ? "transparent" : Colors.blend(Colors.bar, Colors.glass, root.shown)
    }
    // Clicks between the parts stay here.
    MouseArea {
        x: root.reach + root.lean(root.head + sheet.deep)
        y: root.high
        width: root.end - x
        height: root.head + sheet.deep
        onWheel: w => w.accepted = true
    }
    ControlSheet {
        id: sheet
        // It is laid out at its final width from the start.
        x: root.end - root.wide
        y: root.high + root.head
        width: root.wide
        panel: root
    }
    Item {
        x: root.reach
        y: root.high
        width: root.end - x
        height: Theme.barGroup
        clip: root.shown < 1
        Item {
            x: -root.reach
            // Under the icon that is open; it glides to the next one.
            Piece {
                readonly property var place: root.places[root.open] ?? null
                x: (place?.x ?? 0) + (place?.from ?? 0)
                y: root.inset
                width: place?.wide ?? 0
                height: Theme.barGroup - 2 * y
                before: root.tan
                radius: Theme.inner(Theme.radiusGroup, 4)
                color: Colors.glassChosen
                opacity: root.shown
                visible: place !== null
                Behavior on x {
                    enabled: root.shown === 1
                    Glide {}
                }
                Behavior on width {
                    enabled: root.shown === 1
                    Glide {}
                }
            }
            Repeater {
                model: root.names
                ControlPiece {
                    panel: root
                }
            }
        }
    }

    // The chosen row or column of the sheet; none, and the keys are for the piece itself.
    property var chosen: null
    function targets(from) {
        const found = [];
        function walk(item) {
            for (const child of item.children) {
                if (!child.visible)
                    continue;
                if (typeof child.activate === "function")
                    found.push(child);
                else
                    walk(child);
            }
        }
        if (from)
            walk(from);
        return found.filter(t => t.enabled);
    }
    function show(name) {
        at = name;
        chosen = null;
        if (pieces[name].sheet)
            ShellState.section = name;
    }
    function press(name) {
        pieces[name].sheet ? show(name) : pieces[name].act();
    }
    function side(d) {
        show(names[(names.indexOf(at) + d + names.length) % names.length]);
    }
    function handleKey(event) {
        const k = event.key, control = event.modifiers & Qt.ControlModifier;
        const all = at === open ? targets(sheet.body) : [];
        // The sheet is of columns or of rows; the first column has the keys at once.
        const columns = all.length > 0 && all.every(t => t.tall);
        const now = all.includes(chosen) ? chosen : columns ? all[0] : null;
        const up = k === Qt.Key_Up || control && k === Qt.Key_K, down = k === Qt.Key_Down || control && k === Qt.Key_J;
        const back = k === Qt.Key_Left || k === Qt.Key_Backtab, next = k === Qt.Key_Right || k === Qt.Key_Tab;
        if (columns && (up || down || !control && ["h", "l", "-", "+", "="].includes(event.text))) {
            chosen = now;
            now.adjusted(down || event.text === "h" || event.text === "-" ? -1 : 1);
        } else if (up || down) {
            const to = all.indexOf(now) + (up ? -1 : 1);
            chosen = to < 0 ? null : all[Math.min(to, all.length - 1)] ?? null;
            sheet.reveal(chosen);
        } else if (back || next) {
            // Past the columns to the next piece.
            const to = all.indexOf(now) + (next ? 1 : -1);
            columns && to >= 0 && to < all.length ? chosen = all[to] : side(next ? 1 : -1);
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
            now ? now.activate() : at !== open ? press(at) : chosen = all[0] ?? null;
        else if (now?.dismiss && event.text.toLowerCase() === "x")
            now.dismiss();
        else if (event.text.length === 1 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
            // The sheet first: its letters may stand elsewhere too. Caps Lock turns the letters around.
            const other = event.text === event.text.toLowerCase() ? event.text.toUpperCase() : event.text.toLowerCase();
            const row = all.find(t => t.key === event.text), act = letter(event.text) ?? letter(other);
            if (row)
                row.activate();
            else if (act)
                act();
            else
                return false;
        } else
            return false;
        return true;
    }
    readonly property var others: ({
            v: () => Audio.toggleMute(),
            m: () => Audio.toggleMic(),
            g: () => show("levels"),
            e: () => settings(2),
            W: () => {
                if (Network.status.hasWifi && !Network.busy)
                    Network.run({
                        action: "radio",
                        enabled: !Network.status.wifi
                    });
            },
            B: () => {
                if (Bt.adapter)
                    Bt.toggle();
            }
        })
    // The letters work whether or not their piece is in the row; a sheet needs its piece.
    function letter(text) {
        const name = Object.keys(pieces).find(n => pieces[n].key === text && (pieces[n].there ?? true) && (n !== "record" || Recorder.recording) && (!pieces[n].sheet || names.includes(n)));
        return name ? () => press(name) : others[text];
    }
    function settings(tab) {
        ShellState.settingsTab = tab;
        ShellState.go("settings");
    }

    Component {
        id: networkC
        ListNetwork {
            panel: sheet
            onDone: root.parent.forceActiveFocus()
        }
    }
    Component {
        id: bluetoothC
        ListBluetooth {
            panel: sheet
        }
    }
    Component {
        id: sourceC
        ListSource {
            panel: sheet
        }
    }
    Component {
        id: levelsC
        ControlLevels {
            panel: sheet
        }
    }
    Component {
        id: batteryC
        ListBattery {
            panel: sheet
        }
    }
}
