import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.services

// What the settings hold, apart from how it looks: sections of groups of rows. Every setting comes from data/settings.json; a
// row that is not one (an action, a piece of the bar, a display, a key) is made here.
//
// A row: id; name(); help; key, the letter that uses it; kind, what stands at its end: switch (on()), number (part(), shows(), put(0..1)),
// word (shows()), text (shows(), save(text)), key (shows()), tones (tones()) or none; can(); press(); step(by, far);
// changed() and reset() when it has a usual value; shift(dx, dy) and onto(row, before) when it can be moved. What moves a row answers its new id.
Item {
    id: root
    required property var displays
    readonly property var sections: [["general", "General", "Time, widgets, panels, capture", "grid"], ["appearance", "Appearance", "Look, fonts, colour, surfaces", "image"], ["displays", "Displays", "Place, size and scale", "monitor"], ["bar", "Bar", "Pieces, size, island, warnings", "maximize"], ["keys", "Keys", "What each key does", "keyboard"], ["lock", "Lock", "When it locks, what it shows", "lock"]]

    function groups(section) {
        const all = [];
        if (section === "bar")
            all.push(...bars());
        const first = before[section] ?? {}, after = extra[section] ?? {};
        for (const s of Config.schema.filter(s => s.section === section)) {
            let group = all.find(g => g.id === s.group);
            if (!group)
                all.push(group = {
                    id: s.group,
                    head: s.group[0].toUpperCase() + s.group.slice(1),
                    rows: [...(first[s.group] ?? [])]
                });
            if (s.type !== "list" && (!s.when || Config[s.when] && !missing(s)))
                group.rows.push(setting(s));
        }
        for (const g of all)
            g.rows.push(...(after[g.id] ?? []));
        for (const s of Config.schema.filter(s => s.section === section && s.type === "list"))
            all.push(list(s));
        return section === "displays" ? screens() : section === "keys" ? binds() : all;
    }
    // Every row of every section that has the words, those of `near` first.
    function find(text, near) {
        const words = text.trim().toLowerCase().split(/\s+/);
        const order = [near, ...sections.map(s => s[0]).filter(s => s !== near)];
        const found = order.map(section => {
            const title = sections.find(s => s[0] === section)[1];
            const rows = [].concat(...groups(section).map(g => {
                // The words of a setting count from their start: "lock" finds "Lock after", not "24-hour clock".
                const has = r => {
                    const hay = ` ${title} ${g.head} ${r.name()} ${r.kind === "key" ? r.shows() : ""} `.toLowerCase().replace(/[^\p{L}\p{N}]+/gu, " ");
                    return words.every(w => hay.includes(r.kind === "key" ? w : " " + w));
                };
                return g.rows.filter(r => r.kind !== "none" && has(r));
            }));
            return {
                id: section,
                head: title,
                rows
            };
        }).filter(g => g.rows.length);
        return found.length ? found : [
            {
                id: "none",
                head: "Nothing by that name",
                rows: []
            }
        ];
    }

    function missing(s) {
        return s.needs ? !(Extras["has" + s.needs[0].toUpperCase() + s.needs.slice(1)] ?? true) : false;
    }
    function same(a, b) {
        return JSON.stringify(a) === JSON.stringify(b);
    }
    function setting(s) {
        const key = s.key, fixed = Config.fixed.includes(key), lacks = missing(s);
        const set = v => {
            Config[key] = v;
        };
        // Steps land on the grid of `step`, so 0.05 steps never drift to 0.8500000001.
        const clamp = v => Math.max(s.min, Math.min(s.max, Number((Math.round(v / s.step) * s.step).toFixed(4))));
        const word = v => s.type === "choice" ? (s.choices.find(c => c[0] === v) ?? [v, String(v)])[1] : s.percent ? Math.round(v * 100) + " %" : v + (s.unit ?? "");
        const row = {
            id: key,
            key: s.row ?? "",
            help: s.help,
            // Set in Nix as final (Config.fixed): shown, but not changed here.
            name: () => s.label + (fixed ? " · set in nix" : ""),
            can: () => !fixed && !lacks,
            changed: () => !fixed && !same(Config[key], Config.base[key]),
            reset: () => set(Config.base[key]),
            usual: () => s.type === "bool" ? (Config.base[key] ? "on" : "off") : word(Config.base[key]) || "nothing"
        };
        if (lacks)
            return Object.assign(row, {
                kind: "word",
                longest: ["needs " + s.needs],
                shows: () => "needs " + s.needs
            });
        if (s.type === "bool")
            return Object.assign(row, {
                kind: "switch",
                on: () => Config[key],
                press: () => set(!Config[key]),
                step: () => set(!Config[key])
            });
        if (s.type === "choice") {
            const values = s.choices.map(c => c[0]);
            const step = by => set(values[(values.indexOf(Config[key]) + by + values.length) % values.length]);
            return Object.assign(row, {
                kind: "word",
                longest: s.choices.map(c => c[1]),
                shows: () => word(Config[key]),
                press: () => step(1),
                step
            });
        }
        if (s.type === "number")
            return Object.assign(row, {
                kind: "number",
                longest: [word(s.min), word(s.max), word(Number((s.max - s.step).toFixed(4)))],
                shows: () => word(Config[key]),
                part: () => (Config[key] - s.min) / (s.max - s.min),
                put: part => set(clamp(s.min + part * (s.max - s.min))),
                press: () => set(Config[key] >= s.max ? s.min : clamp(Config[key] + (s.jump ?? s.step))),
                step: (by, far) => set(clamp(Config[key] + by * (far ? s.jump ?? s.step : s.step)))
            });
        return Object.assign(row, {
            kind: "text",
            shows: () => Config[key],
            holder: s.placeholder ?? "",
            tone: /^colour/.test(key) ? () => ({
                        colourRed: Colors.red,
                        colourYellow: Colors.yellow,
                        colourGreen: Colors.green
                    })[key] : null,
            save: text => set(text)
        });
    }

    // A list with choices: a row for each, the chosen ones first, in their order.
    function list(s) {
        const key = s.key, fixed = Config.fixed.includes(key), all = s.choices.map(c => c[0]);
        const now = () => Config[key], names = l => l.concat(all.filter(n => !l.includes(n)));
        const put = (next, name) => {
            Config[key] = next;
            return key + names(next).indexOf(name);
        };
        const changed = () => !fixed && !same(now(), Config.base[key]), reset = () => {
            Config[key] = Config.base[key];
        };
        return {
            id: key,
            head: s.label + (fixed ? " · set in nix" : ""),
            rows: names(now()).map((_, i) => {
                const name = () => names(now())[i];
                const shift = (dx, dy) => {
                    const l = [...now()], j = i + (dy || dx);
                    if (i >= l.length || s.ordered === false || j < 0 || j >= l.length)
                        return;
                    [l[i], l[j]] = [l[j], l[i]];
                    return put(l, l[j]);
                };
                return {
                    id: key + i,
                    list: key,
                    place: i,
                    key: "",
                    help: s.help,
                    kind: "switch",
                    name: () => (s.choices.find(c => c[0] === name()) ?? [name(), name()])[1],
                    longest: s.choices.map(c => c[1]),
                    can: () => !fixed,
                    on: () => now().includes(name()),
                    press: () => {
                        const own = name(), l = now(), next = l.includes(own) ? l.filter(n => n !== own) : l.concat([own]);
                        if (next.length >= (s.min ?? 0))
                            return put(next, own);
                    },
                    step: by => shift(0, by),
                    shift: s.ordered === false ? null : shift,
                    onto: s.ordered === false ? null : (row, below) => {
                        const l = [...now()];
                        if (row.list !== key || i >= l.length)
                            return;
                        const own = l.splice(i, 1)[0];
                        l.splice(Math.min(l.length, row.place + (below ? 1 : 0) - (row.place > i ? 1 : 0)), 0, own);
                        return put(l, own);
                    },
                    changed,
                    reset
                };
            })
        };
    }

    // An action, or a switch that is not a setting.
    function act(id, key, name, help, press, more) {
        return Object.assign({
            id,
            key,
            help,
            kind: "word",
            name: () => name,
            shows: () => "",
            can: () => true,
            press
        }, more);
    }
    readonly property var before: ({
            appearance: {
                look: [act("wallpaper", "w", "Wallpaper", "The picker, a ribbon of all pictures in the folder. Closing it comes back here.", () => {
                        ShellState.wallpapersFrom = "settings";
                        ShellState.go("wallpapers");
                    }, {
                        name: () => "Wallpaper" + (Config.fixed.includes("wallpaper") ? " · set in nix" : ""),
                        shows: () => Config.wallpaper.split("/").pop(),
                        can: () => !Config.fixed.includes("wallpaper")
                    })],
                colour: [act("tones", "", "From the wallpaper", "The colours in use. All but red, yellow and green come from the wallpaper.", null, {
                        kind: "tones",
                        tones: () => [Colors.raised, Colors.glassChosen, Colors.accent, Colors.glassBright, Colors.red, Colors.yellow, Colors.green]
                    })]
            }
        })
    readonly property var extra: ({
            general: {
                "time and screen": [act("awake", "a", "Keep awake", "The session does not lock and the screens stay on, until you turn it off or log out.", () => {
                        ShellState.caffeine = !ShellState.caffeine;
                    }, {
                        kind: "switch",
                        on: () => ShellState.caffeine
                    }), act("keyboard", "i", "On-screen keyboard", "A keyboard at the bottom of the screen that types into the window in use.", () => {
                        Extras.keyboard = !Extras.keyboard;
                    }, Extras.hasWtype ? {
                        kind: "switch",
                        on: () => Extras.keyboard
                    } : {
                        shows: () => "needs wtype",
                        can: () => false
                    }), act("dark", "x", "Turn screens off", "They come back with a key or the pointer.", () => {
                        ShellState.close();
                        Extras.screenOff();
                    }, {
                        shows: () => Extras.hasWlopm ? "" : "needs wlopm",
                        can: () => Extras.hasWlopm
                    })]
            },
            appearance: {
                desktop: [act("arrange", "j", "Arrange widgets", "Move, add and remove what stands on the desktop.", () => {
                        ShellState.open("widgets");
                    }, {
                        name: () => "Arrange widgets" + (Config.fixed.includes("widgets") ? " · set in nix" : ""),
                        shows: () => Widgets.list.length + " now",
                        can: () => !Config.fixed.includes("widgets")
                    })]
            }
        })

    // The bar editor: which bar, then its modules in three places, and those it does not have.
    property string barOf: ""
    readonly property string barKey: barOf ? "barScreens" : "bar"
    readonly property bool barFixed: Config.fixed.includes(barKey)
    // A display without a bar of its own has that of all others.
    readonly property bool barOwn: !barOf || !!Config.barScreens[barOf]
    readonly property var barSet: barOf ? Config.barScreens[barOf] ?? Config.barScreens.side ?? {} : Config.bar
    // shortcut: must follow Bar.modules by hand; add a name there and here.
    readonly property var modules: ({
            mark: ["Mark", "The sign at the start of the bar. It opens the launcher."],
            workspaces: ["Workspaces", "The workspaces of this display, with the signs of their windows."],
            window: ["Window title", "The name of the window in use."],
            island: ["Island", "The clock, the song and what just happened."],
            clock: ["Clock", "The time and the date, without the rest of the island."],
            privacy: ["Privacy", "Shows while a program uses the microphone, the camera or the screen."],
            stats: ["Load", "What is busy or nearly full."],
            recording: ["Recording", "Shows while the screen is recorded, and stops it."],
            tray: ["Tray", "The signs of programs that run in the background."],
            authix: ["Codes", "The authenticator."],
            status: ["Status", "Network, Bluetooth, sound, battery: the rows are under Status icons."],
            notifications: ["Messages", "How many wait."],
            weather: ["Weather", "The weather now."],
            power: ["Power", "Lock, sleep, log out, restart, power off."]
        })
    function putBar(set) {
        if (barFixed)
            return;
        if (!barOf)
            Config.bar = Object.assign({}, Config.bar, set);
        else
            Config.barScreens = Object.assign({}, Config.barScreens, {
                [barOf]: set
            });
    }
    readonly property var places: ["left", "center", "right"]
    // Takes a module out of where it is and puts it at `at` of `place`; no place hides it.
    function putModule(name, place, at) {
        const set = {};
        for (const p of places)
            set[p] = (barSet[p] ?? []).filter(n => n !== name);
        set[place]?.splice(at ?? set[place].length, 0, name);
        putBar(set);
        return "module " + name;
    }
    function bars() {
        const others = [...new Set(Quickshell.screens.map(s => s.name).filter(n => !Shale.isPrimary(n)).concat(Object.keys(Config.barScreens).filter(n => n !== "side")))];
        const pick = (of, name, help) => act("bar " + of, "", name, help, () => {
                root.barOf = of;
                return "bar " + of;
            }, {
                live: () => root.barOf === of,
                shows: () => !of || of === "side" ? "" : Config.barScreens[of] ? "own" : "as all others",
                longest: ["as all others"],
                changed: () => of ? !Config.fixed.includes("barScreens") && !same(Config.barScreens[of], Config.base.barScreens[of]) : !Config.fixed.includes("bar") && !same(Config.bar, Config.base.bar),
                usual: () => !of || of === "side" ? "as it came" : "as all others",
                reset: () => {
                    if (!of) {
                        Config.bar = Config.base.bar;
                        return;
                    }
                    const next = Object.assign({}, Config.barScreens);
                    if (Config.base.barScreens[of])
                        next[of] = Config.base.barScreens[of];
                    else
                        delete next[of];
                    Config.barScreens = next;
                }
            });
        const hidden = Object.keys(modules).filter(n => !places.some(p => (barSet[p] ?? []).includes(n)));
        const group = (id, head, place, names) => ({
                    id: "bar " + id,
                    head,
                    rows: names.length ? names.map((name, i) => module(name, place, i, names)) : [
                        {
                            id: "none " + id,
                            key: "",
                            help: "",
                            kind: "none",
                            place: 0,
                            module: "",
                            of: place,
                            name: () => "nothing here",
                            can: () => false
                        }
                    ]
                });
        return [
            {
                id: "which",
                head: "Bar of",
                rows: [pick("", "Main display", "The bar of the display with the island and the launcher."), pick("side", "All others", "The bar of each display that has none of its own.")].concat(others.map(n => pick(n, n, "This display alone. Moving a piece gives it a bar of its own.")))
            },
            group("left", "Left", "left", barSet.left ?? []), group("center", "Middle", "center", barSet.center ?? []), group("right", "Right", "right", barSet.right ?? []), group("hidden", "Not shown", "", hidden)];
    }
    function module(name, place, i, names) {
        const plain = modules[name] ?? [name, "A piece of a plugin."];
        return {
            id: "module " + name,
            key: "",
            help: plain[1] + " Drag it to another place, or shift with h j k l.",
            kind: "switch",
            name: () => plain[0],
            longest: Object.keys(modules).map(n => modules[n][0]),
            module: name,
            of: place,
            place: i,
            can: () => !barFixed,
            on: () => place !== "",
            press: () => putModule(name, place ? "" : "right"),
            // To the place beside it, or one further in its own.
            shift: (dx, dy) => {
                if (dy)
                    return place && i + dy >= 0 && i + dy < names.length ? putModule(name, place, i + dy) : undefined;
                const all = [...places, ""], to = all.indexOf(place) + dx;
                if (to >= 0 && to < all.length)
                    return putModule(name, all[to], dx > 0 ? 0 : undefined);
            },
            onto: (row, below) => {
                if (row.module !== undefined)
                    return putModule(name, row.of, Math.max(0, row.place + (below ? 1 : 0) - (row.of === place && row.place > i ? 1 : 0)));
            }
        };
    }

    // The keys, as Shale has them now.
    function binds() {
        const twice = {};
        for (const l of Keybinds.duplicates)
            for (const c of l)
                twice[c] = l.filter(o => o !== c);
        return ["shell", "windows", "scratchpads", "apps", "media"].map(group => ({
                    id: group,
                    head: group[0].toUpperCase() + group.slice(1),
                    rows: Keybinds.binds.filter(b => b.group === group).map((b, i) => act("bind " + group + i, "", b.label[0].toUpperCase() + b.label.slice(1), "", () => {
                            ShellState.close();
                            Quickshell.execDetached(["sh", "-c", b.command]);
                        }, {
                            kind: "key",
                            twice: !!twice[b.combo],
                            help: twice[b.combo] ? "Another key does the same: " + Keybinds.binds.filter(o => twice[b.combo].includes(o.combo)).map(o => o.keys).join(", ") : "Enter or a click does it now. The keys are set in the configuration of Shale.",
                            shows: () => b.keys,
                            longest: [b.keys]
                        }))
                })).filter(g => g.rows.length);
    }

    // The displays: the map, the one that is chosen, and what to do with the layout.
    function screens() {
        const d = displays, can = () => d.selected !== null && d.editable;
        const cycles = (id, key, name, help, longest, shows, step, able) => act(id, key, name, help, () => step(1), {
                shows,
                longest,
                step,
                can: () => can() && able()
            });
        const waits = Displays.pending !== null;
        return [
            {
                id: "map",
                map: true,
                rows: []
            },
            {
                id: "screen",
                head: d.selected ? d.selected.description || d.selected.connector : "No screen",
                rows: [act("enabled", "e", "In use", "Off: windows go to the others.", () => d.update("enabled", !d.selected.enabled), {
                        kind: "switch",
                        on: () => d.selected?.enabled ?? false,
                        can
                    }), cycles("resolution", "r", "Resolution", "", d.resolutions.map(r => r.label), () => d.selected ? d.selected.width + " × " + d.selected.height : "", d.cycleResolution, () => d.resolutions.length > 1), cycles("rate", "f", "Refresh rate", "", d.rates.map(r => r.label), () => d.rates.find(m => m.refresh === d.selected?.refresh)?.label ?? "", d.cycleRate, () => d.rates.length > 1), cycles("scale", "s", "Scale", "How large things are, and the room that is left.", d.scales.map(r => r.label), () => d.scales.find(o => Math.abs(o.scale - (d.selected?.scale ?? 1)) < 0.005)?.label ?? "", d.cycleScale, () => true), cycles("turned", "o", "Orientation", "", d.orientations, () => d.orientations[d.selected?.transform ?? 0], by => d.update("transform", ((d.selected.transform ?? 0) + by + d.orientations.length) % d.orientations.length), () => true), act("place", "", "Position", "Drag the display on the map, or shift with h j k l.", null, {
                        shows: () => d.selected ? d.selected.x + ", " + d.selected.y : "",
                        longest: ["-10000, -10000"],
                        shift: (dx, dy) => {
                            const by = Math.round(16 / Math.max(0.001, d.mapping.factor));
                            d.nudge(dx * by, dy * by);
                        }
                    })]
            },
            {
                id: "layout",
                head: waits ? `Keep this layout? Back in ${Displays.remaining} s` : "Layout",
                tone: waits ? Colors.yellow : undefined,
                // As wide as what it asks.
                least: "Keep this layout? Back in 00 s",
                rows: (waits ? [act("keep", "y", "Keep it", "It comes back when the same displays are connected.", () => Displays.keep(), {
                            can: () => !Displays.busy
                        }), act("revert", "n", "Go back", "To the layout before the test.", () => Displays.revert(), {
                            can: () => !Displays.busy
                        })] : [act("test", "t", Displays.busy ? "Applying" : "Test it", "Shows the layout. It goes back by itself unless you keep it.", () => Displays.test(d.draft), {
                            can: () => d.dirty && !Displays.busy
                        }), act("undo", "u", "Undo", "Back to the layout in use.", () => d.reset(), {
                            can: () => d.dirty && !Displays.busy
                        })]).concat([
                    {
                        id: "state",
                        key: "",
                        help: "",
                        kind: "none",
                        colour: Displays.error ? Colors.red : undefined,
                        name: () => Displays.error || (waits ? "" : d.dirty ? "changed, not in use yet" : Displays.hasSaved ? "kept, back on reconnect" : "not kept for these displays"),
                        can: () => false
                    }
                ])
            }
        ];
    }
}
