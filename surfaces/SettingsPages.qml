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
    readonly property var sections: [["general", Tr.t("section.general"), Tr.t("section.general.about"), "grid"], ["appearance", Tr.t("section.appearance"), Tr.t("section.appearance.about"), "image"], ["displays", Tr.t("section.displays"), Tr.t("section.displays.about"), "monitor"], ["bar", Tr.t("section.bar"), Tr.t("section.bar.about"), "maximize"], ["keys", Tr.t("action.keys"), Tr.t("section.keys.about"), "keyboard"], ["lock", Tr.t("section.lock"), Tr.t("section.lock.about"), "lock"]]

    // `whole`: all there is, or the ones most people change and those that are changed.
    // `when` of a setting: another that is on, or one that has a value ("key=value"); with | one of them is enough.
    function applies(when) {
        return when.split("|").some(w => {
            const [key, value] = w.split("=");
            return value === undefined ? Config[key] : Config[key] === value;
        });
    }
    function groups(section, whole) {
        const all = [];
        if (section === "bar")
            all.push(...bars());
        const first = before[section] ?? {}, after = extra[section] ?? {};
        const shows = s => whole || s.basic || !same(Config[s.key], Config.base[s.key]);
        for (const s of Config.schema.filter(s => s.section === section && shows(s))) {
            let group = all.find(g => g.id === s.group);
            if (!group)
                all.push(group = {
                    id: s.group,
                    head: Tr.t("settings.group." + s.group),
                    rows: [...(first[s.group] ?? [])]
                });
            if (s.type !== "list" && (!s.when || applies(s.when) && !missing(s)))
                group.rows.push(setting(s));
        }
        for (const g of all)
            g.rows.push(...(after[g.id] ?? []));
        for (const s of Config.schema.filter(s => s.section === section && s.type === "list" && shows(s)))
            // Beside the group it belongs to.
            all.splice(all.reduce((at, g, i) => g.id === s.group || g.of === s.group ? i + 1 : at, all.length), 0, Object.assign(list(plugged(s)), {
                of: s.group
            }));
        const dock = all.findIndex(g => g.id === "dock");
        if (section === "appearance" && dock >= 0 && Config.dock)
            all.splice(dock + 1, 0, docked());
        return section === "displays" ? screens() : section === "keys" ? binds() : all.filter(g => g.rows.length);
    }
    // Every row of every section that has the words, those of `near` first.
    function find(text, near) {
        const words = text.trim().toLowerCase().split(/\s+/);
        const order = [near, ...sections.map(s => s[0]).filter(s => s !== near)];
        const found = order.map(section => {
            const title = sections.find(s => s[0] === section)[1];
            const rows = [].concat(...groups(section, true).map(g => {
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
                head: Tr.t("settings.none"),
                rows: []
            }
        ];
    }

    // Set in Nix as final (Config.fixed).
    function titled(name, fixed) {
        return fixed ? Tr.t("settings.fixed", {
            name
        }) : name;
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
        const word = v => s.type === "choice" ? Tr.choice(s, v) : s.percent ? Math.round(v * 100) + " %" : v + (Tr.setting(s, "unit") ?? "");
        const row = {
            id: key,
            key: s.row ?? "",
            help: Tr.setting(s, "help"),
            // Set in Nix as final (Config.fixed): shown, but not changed here.
            name: () => titled(Tr.setting(s, "label"), fixed),
            can: () => !fixed && !lacks,
            changed: () => !fixed && !same(Config[key], Config.base[key]),
            reset: () => set(Config.base[key]),
            usual: () => s.type === "bool" ? (Config.base[key] ? Tr.t("state.on") : Tr.t("state.off")) : word(Config.base[key]) || Tr.t("state.nothing")
        };
        if (lacks)
            return Object.assign(row, {
                kind: "word",
                longest: [Tr.t("state.needs", {
                        name: s.needs
                    })],
                shows: () => Tr.t("state.needs", {
                        name: s.needs
                    })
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
                longest: values.map(word),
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
            holder: Tr.setting(s, "placeholder") ?? "",
            tone: /^colour/.test(key) ? () => ({
                        colourRed: Colors.red,
                        colourYellow: Colors.yellow,
                        colourGreen: Colors.green
                    })[key] : null,
            save: text => set(text)
        });
    }

    // The names of plugins are choices too.
    function plugged(s) {
        return s.plugins ? Object.assign({}, s, {
            choices: s.choices.concat(Plugins.choices(s.key === "launcherModes" ? "Launcher" : "Dash", Config[s.key]))
        }) : s;
    }
    // The apps of the dock: the pinned ones, those that are there because they are used most, and a way to more.
    function docked() {
        const own = DockApps.pinned, often = DockApps.often, spec = Config.schema.find(s => s.key === "dockPinned");
        const made = list(Object.assign({}, spec, {
            label: Tr.t("dock.apps"),
            choices: own.concat(often).map(e => [e.id, e.name])
        }));
        made.rows.forEach((r, i) => {
            r.help = i < own.length ? Tr.t("dock.pinned.help") : Tr.t("dock.often.help");
        });
        made.rows.push(act("dockAdd", "", Tr.t("dock.add"), Tr.t("dock.add.help"), () => ShellState.pick("dock"), {
            can: () => !DockApps.fixed
        }));
        return made;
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
            head: titled(Tr.setting(s, "label"), fixed),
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
                    help: Tr.setting(s, "help"),
                    kind: "switch",
                    name: () => Tr.choice(s, name()),
                    longest: s.choices.map(c => Tr.choice(s, c[0])),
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
                look: [act("wallpaper", "w", "", Tr.t("act.wallpaper.help"), () => {
                        ShellState.wallpapersFrom = "settings";
                        ShellState.go("wallpapers");
                    }, {
                        name: () => titled(Tr.t("act.wallpaper"), Config.fixed.includes("wallpaper")),
                        shows: () => Config.wallpaper.split("/").pop(),
                        can: () => !Config.fixed.includes("wallpaper")
                    })],
                colour: [act("tones", "", Tr.t("act.colors"), Tr.t("act.colors.help"), null, {
                        kind: "tones",
                        tones: () => [Colors.raised, Colors.glassChosen, Colors.accent, Colors.glassBright, Colors.red, Colors.yellow, Colors.green]
                    })]
            }
        })
    readonly property var extra: ({
            general: {
                "time and screen": [act("awake", "a", Tr.t("switch.awake"), Tr.t("act.awake.help"), () => {
                        ShellState.caffeine = !ShellState.caffeine;
                    }, {
                        kind: "switch",
                        on: () => ShellState.caffeine
                    }), act("keyboard", "i", Tr.t("switch.keyboard"), Tr.t("act.keyboard.help"), () => {
                        Extras.keyboard = !Extras.keyboard;
                    }, Extras.hasWtype ? {
                        kind: "switch",
                        on: () => Extras.keyboard
                    } : {
                        shows: () => Tr.t("state.needs", {
                                name: "wtype"
                            }),
                        can: () => false
                    }), act("dark", "x", Tr.t("act.dark"), Tr.t("act.dark.help"), () => {
                        ShellState.close();
                        Extras.screenOff();
                    }, {
                        shows: () => Extras.hasWlopm ? "" : Tr.t("state.needs", {
                                name: "wlopm"
                            }),
                        can: () => Extras.hasWlopm
                    })]
            },
            appearance: {
                desktop: [act("arrange", "j", "", Tr.t("act.widgets.help"), () => {
                        ShellState.open("widgets");
                    }, {
                        name: () => titled(Tr.t("menu.widgets"), Config.fixed.includes("widgets")),
                        shows: () => Tr.t("count.widgets", {
                                n: Widgets.list.length
                            }),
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
            mark: [Tr.t("module.mark"), Tr.t("module.mark.help")],
            workspaces: [Tr.t("module.workspaces"), Tr.t("module.workspaces.help")],
            window: [Tr.t("module.window"), Tr.t("module.window.help")],
            island: [Tr.t("module.island"), Tr.t("module.island.help")],
            clock: [Tr.t("module.clock"), Tr.t("module.clock.help")],
            privacy: [Tr.t("module.privacy"), Tr.t("module.privacy.help")],
            stats: [Tr.t("module.stats"), Tr.t("module.stats.help")],
            recording: [Tr.t("module.recording"), Tr.t("module.recording.help")],
            tray: [Tr.t("module.tray"), Tr.t("module.tray.help")],
            authix: [Tr.t("module.authix"), Tr.t("module.authix.help")],
            status: [Tr.t("module.status"), Tr.t("module.status.help")],
            notifications: [Tr.t("module.notifications"), Tr.t("module.notifications.help")],
            weather: [Tr.t("module.weather"), Tr.t("module.weather.help")],
            power: [Tr.t("module.power"), Tr.t("module.power.help")]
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
                shows: () => !of || of === "side" ? "" : Config.barScreens[of] ? Tr.t("bars.own") : Tr.t("bars.shared"),
                longest: [Tr.t("bars.shared")],
                changed: () => of ? !Config.fixed.includes("barScreens") && !same(Config.barScreens[of], Config.base.barScreens[of]) : !Config.fixed.includes("bar") && !same(Config.bar, Config.base.bar),
                usual: () => !of || of === "side" ? Tr.t("bars.usual") : Tr.t("bars.shared"),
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
                    alone: true,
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
                            name: () => Tr.t("bars.empty"),
                            can: () => false
                        }
                    ]
                });
        return [
            {
                id: "which",
                alone: true,
                head: Tr.t("bars.which"),
                rows: [pick("", Tr.t("bars.main"), Tr.t("bars.main.help")), pick("side", Tr.t("bars.others"), Tr.t("bars.others.help"))].concat(others.map(n => pick(n, n, Tr.t("bars.one.help"))))
            },
            group("left", Tr.t("bars.left"), "left", barSet.left ?? []), group("center", Tr.t("bars.center"), "center", barSet.center ?? []), group("right", Tr.t("bars.right"), "right", barSet.right ?? []), group("hidden", Tr.t("bars.hidden"), "", hidden)];
    }
    function module(name, place, i, names) {
        const plain = modules[name] ?? [name, Tr.t("module.plugin.help")];
        return {
            id: "module " + name,
            key: "",
            help: plain[1] + " " + Tr.t("module.move.help"),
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
                    head: Tr.t("binds." + group),
                    rows: Keybinds.binds.filter(b => b.group === group).map((b, i) => act("bind " + group + i, "", b.label, "", () => {
                            ShellState.close();
                            Quickshell.execDetached(["sh", "-c", b.command]);
                        }, {
                            kind: "key",
                            twice: !!twice[b.combo],
                            help: twice[b.combo] ? Tr.t("binds.twice", {
                                keys: Keybinds.binds.filter(o => twice[b.combo].includes(o.combo)).map(o => o.keys).join(", ")
                            }) : Tr.t("binds.help"),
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
        const waits = Displays.pending !== null, several = d.draft.length > 1;
        const enabled = act("enabled", "e", Tr.t("displays.enabled"), Tr.t("displays.enabled.help"), () => d.update("enabled", !d.selected.enabled), {
            kind: "switch",
            on: () => d.selected?.enabled ?? false,
            can
        });
        const place = act("place", "", Tr.t("displays.place"), Tr.t("displays.place.help"), null, {
            shows: () => d.selected ? d.selected.x + ", " + d.selected.y : "",
            longest: ["-10000, -10000"],
            shift: (dx, dy) => {
                const by = Math.round(16 / Math.max(0.001, d.mapping.factor));
                d.nudge(dx * by, dy * by);
            }
        });
        const rate = cycles("rate", "f", Tr.t("displays.rate"), "", d.rates.map(r => r.label), () => d.rates.find(m => m.refresh === d.selected?.refresh)?.label ?? "", d.cycleRate, () => d.rates.length > 1);
        // One line of the last column that only says something.
        const line = (id, text, colour) => ({
                    id,
                    key: "",
                    help: "",
                    kind: "none",
                    colour,
                    name: () => text,
                    can: () => false
                });
        // Where one display is alone there is nothing to arrange, and it cannot go off: the map only shows it.
        return [
            {
                id: "map",
                map: true,
                rows: []
            },
            {
                id: "screen",
                head: d.selected ? d.selected.description || d.selected.connector : Tr.t("displays.noneChosen"),
                rows: (several ? [enabled] : []).concat([cycles("resolution", "r", Tr.t("displays.resolution"), Tr.t("displays.resolution.help"), d.resolutions.map(r => r.label), () => d.selected ? d.selected.width + " × " + d.selected.height : "", d.cycleResolution, () => d.resolutions.length > 1)], d.rates.some(r => r.refresh > 0) ? [rate] : [], [cycles("scale", "s", Tr.t("displays.scale"), Tr.t("displays.scale.help"), d.scales.map(r => r.label), () => d.scales.find(o => Math.abs(o.scale - (d.selected?.scale ?? 1)) < 0.005)?.label ?? "", d.cycleScale, () => true), cycles("turned", "o", Tr.t("displays.turned"), Tr.t("displays.turned.help"), d.orientations, () => d.orientations[d.selected?.transform ?? 0], by => d.update("transform", ((d.selected.transform ?? 0) + by + d.orientations.length) % d.orientations.length), () => true)], several ? [place] : [])
            },
            {
                id: "layout",
                alone: true,
                head: waits ? Tr.t("displays.keepAsk", {
                    n: Displays.remaining
                }) : d.dirty ? Tr.t("displays.dirty") : Tr.t("displays.clean"),
                tone: waits || d.dirty ? Colors.yellow : undefined,
                // As wide as what it asks.
                least: Tr.t("displays.keepAsk", {
                    n: "00"
                }),
                rows: (Displays.error ? [line("state", Displays.error, Colors.red)] : []).concat(waits ? [act("keep", "y", Tr.t("displays.keep"), Tr.t("displays.keep.help"), () => Displays.keep(), {
                        can: () => !Displays.busy
                    }), act("revert", "n", Tr.t("displays.revert"), Tr.t("displays.revert.help"), () => Displays.revert(), {
                        can: () => !Displays.busy
                    })] : d.dirty ? [act("test", "t", Displays.busy ? Tr.t("displays.applying") : Tr.t("displays.test"), Tr.t("displays.test.help"), () => Displays.test(d.draft), {
                        can: () => !Displays.busy
                    }), act("undo", "u", Tr.t("displays.undo"), Tr.t("displays.undo.help"), () => d.reset(), {
                        can: () => !Displays.busy
                    })] : [line("how1", Tr.t("displays.how1")), line("how2", Tr.t("displays.how2")), line("how3", Tr.t("displays.how3"))])
            }
        ];
    }
}
