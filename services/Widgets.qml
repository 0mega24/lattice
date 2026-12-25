pragma Singleton
import QtQuick
import Quickshell
import qs.config
import qs.theme
import "../components/apart.js" as Apart
import "../components/place.js" as Place

// The desktop widgets: which ones, on which screen and where (Config.widgets), what is selected, and
// the moves of the edit mode (panel "widgets"). A place counts from the left and top edge, or from
// the right and bottom edge when it is negative, so a layout holds at any screen size.
Singleton {
    id: root

    // Name, label, the key that adds or removes it, and its sign.
    readonly property var kinds: [["clock", Tr.t("widget.clock"), "o", "clock"], ["system", Tr.t("widget.system"), "s", "cpu"], ["storage", Tr.t("widget.storage"), "r", "hard-drive"], ["media", Tr.t("widget.media"), "m", "music"], ["weather", Tr.t("widget.weather"), "w", "cloud-sun"], ["date", Tr.t("widget.date"), "d", "calendar-1"], ["calendar", Tr.t("widget.calendar"), "c", "calendar"], ["shortcuts", Tr.t("widget.shortcuts"), "a", "grid"]]
    readonly property int step: Config.widgetGrid
    readonly property bool editing: ShellState.panel === "widgets"

    // The known entries, one of each kind for a display, each with an id that lasts while the list only grows or moves: item:nth.
    readonly property var list: {
        const seen = {}, known = (Config.widgets ?? []).filter(w => kinds.some(k => k[0] === w?.item));
        const same = (a, b) => a.item === b.item && (a.screen || "primary") === (b.screen || "primary");
        return known.filter((w, i) => known.findIndex(o => same(o, w)) === i).map(w => {
            seen[w.item] = (seen[w.item] ?? 0) + 1;
            return {
                id: w.item + ":" + seen[w.item],
                item: w.item,
                screen: w.screen || "primary",
                x: Number(w.x) || step,
                y: Number(w.y) || step,
                layer: w.layer || ""
            };
        });
    }
    readonly property var ids: list.map(w => w.id)
    // The primary, then the others from left to right: keys 1 to 9.
    readonly property var screens: [...Quickshell.screens].sort((a, b) => Shale.isPrimary(b.name) - Shale.isPrimary(a.name) || a.x - b.x)

    property var selected: []
    // The one under the pointer.
    property string under: ""
    // The size each widget has now, by id: its content sets it.
    property var sizes: ({})
    // The box that a drag draws, on the whole desktop, while there is one.
    property bool boxed: false
    property rect box
    // How far the selected widgets are being dragged.
    property point drag: Qt.point(0, 0)
    onEditingChanged: {
        drag = Qt.point(0, 0);
        under = "";
        if (!editing)
            selected = [];
    }

    function measure(id, w, h) {
        sizes = Object.assign({}, sizes, {
            [id]: [w, h]
        });
    }
    function find(id) {
        return list.find(w => w.id === id) ?? null;
    }
    function screenFor(name) {
        return (name === "primary" ? screens[0] : screens.find(s => s.name === name)) ?? null;
    }
    // The first free pixel from the top: under the bar.
    readonly property int roof: Theme.barHeight + step

    function pixel(at, size, total, low) {
        return Math.max(low, Math.min(total - size - step, at < 0 ? total - size + at : at));
    }
    // The nearest step, counted from the nearer edge.
    function settle(at, size, total, low) {
        const px = Math.max(low, Math.min(total - size - step, at)), snap = v => Math.max(step, Math.round(v / step) * step);
        return px + size / 2 > total / 2 ? -snap(total - size - px) : Math.max(low, snap(px));
    }
    // The entry `w`, moved by a number of pixels.
    function moved(w, dx, dy) {
        const s = screenFor(w.screen), [sw, sh] = sizes[w.id] ?? [0, 0];
        return !s ? w : Object.assign({}, w, {
            x: dx ? settle(pixel(w.x, sw, s.width, step) + dx, sw, s.width, step) : w.x,
            y: dy ? settle(pixel(w.y, sh, s.height, roof) + dy, sh, s.height, roof) : w.y
        });
    }
    // What a widget of the primary can be behind on this picture; "" is in front.
    // "auto" goes by its place, and "seek" moves it to the nearest edge of a layer.
    readonly property var layers: ["front", "auto", "seek"].concat(["subject"].concat(DeepClock.names).filter(n => DeepClock.cuts[n]))
    function layerOf(w) {
        return w?.layer || Config.widgetDepth;
    }
    // How much of each kind may be behind, against the others: what is read at a glance can lose more than a row of numbers. Shortcuts
    // are for the pointer, so nothing covers them.
    readonly property var weights: ({
            clock: 1.6,
            date: 1.2,
            media: 1.1,
            weather: 1,
            storage: 0.7,
            system: 0.6,
            calendar: 0.4,
            shortcuts: 0
        })
    // How wide the sides are that may go behind, left and right: a row of numbers starts with a meter and ends with a digit.
    readonly property var edges: ({
            storage: [0.05, 0],
            system: [0.05, 0],
            calendar: [0.05, 0]
        })
    // The layer that each one is behind now, by id.
    readonly property var depths: {
        const out = {};
        for (const w of list) {
            const s = screenFor(w.screen), how = layerOf(w);
            if (!s || how === "front" || !DeepClock.shownOn(s.name))
                continue;
            if (how !== "auto" && how !== "seek") {
                out[w.id] = how;
                continue;
            }
            const r = places[w.id], p = pad(w);
            if (r)
                out[w.id] = Place.behind(DeepClock.covers(s), {
                    x: (r.x + p) / s.width,
                    y: (r.y + p) / s.height,
                    w: (r.width - 2 * p) / s.width,
                    h: (r.height - 2 * p) / s.height
                }, Config.widgetCover * weights[w.item], edges[w.item] ?? [0.22, 0.22]);
        }
        return out;
    }
    // The answers of Place.seek for a while: the places are worked out again with each step of a drag.
    readonly property var sought: ({})
    function seek(w, box, taken, s) {
        const limit = Config.widgetCover * weights[w.item];
        if (layerOf(w) !== "seek" || !limit || !DeepClock.shownOn(s.name))
            return null;
        const covers = DeepClock.covers(s), key = JSON.stringify([w.id, box, taken, limit, DeepClock.known[s.name].key]);
        if (!(key in sought)) {
            if (Object.keys(sought).length > 60)
                Object.keys(sought).forEach(k => delete sought[k]);
            sought[key] = Place.seek(covers, box, limit, edges[w.item] ?? [0.22, 0.22], taken, {
                x: step,
                y: roof,
                w: s.width - 2 * step,
                h: s.height - roof - step
            }, step, s.width, s.height);
        }
        return sought[key];
    }
    function setLayer(id, layer) {
        if (layer === Config.widgetDepth)
            layer = "";
        save(list.map(w => w.id === id ? Object.assign({}, w, {
                layer
            }) : w));
    }
    // The date stands below the big clock and moves with it, and the song below the clock, the big one or the small one.
    function clockOf(w) {
        return list.find(o => o.item === "clock" && screenFor(o.screen)?.name === screenFor(w.screen)?.name) ?? null;
    }
    function has(item, screen) {
        return list.some(w => w.item === item && screenFor(w.screen)?.name === screen?.name);
    }
    function follows(w) {
        if (w?.item === "media")
            return Config.songPlace === "clock" && clockOf(w) !== null;
        return w?.item === "clock" && Config.clockDate === "clock" && DeepClock.on && DeepClock.screen.name === screenFor(w.screen)?.name;
    }
    // The air around the content of a widget: the padding of its ground, or as much as an edge without one needs.
    function pad(w) {
        return w.item === "deep" ? 0 : w.item === "clock" || follows(w) ? 12 : Config.widgetOpacity === 0 ? 28 : 14;
    }
    // The ones with nothing to show now take no room.
    property var idle: ({})
    function rest(id, on) {
        if (!!idle[id] !== on)
            idle = Object.assign({}, idle, {
                [id]: on
            });
    }
    // Where each one is. Its own place is where it was put; on a screen too small for that, or where another one has grown, it goes to the
    // nearest free one instead, so no two lie over each other. What is being dragged goes where the hand is.
    readonly property var places: {
        const out = {};
        for (const s of screens) {
            const deep = DeepClock.on && DeepClock.screen.name === s.name, here = list.filter(w => screenFor(w.screen)?.name === s.name);
            const first = w => w.item === "clock" ? 0 : follows(w) ? 1 : 2, taken = [];
            const all = (deep ? [
                    {
                        id: "deep",
                        item: "deep"
                    }
                ] : []).concat(here.map((w, i) => [w, i]).sort((a, b) => first(a[0]) - first(b[0]) || a[1] - b[1]).map(p => p[0]));
            for (const w of all) {
                const r = wanted(w.id, out), p = pad(w), box = {
                    x: r.x + p,
                    y: r.y + p,
                    w: r.width - 2 * p,
                    h: r.height - 2 * p
                };
                out[w.id] = r;
                if (idle[w.id] && !editing || selected.includes(w.id) || box.w <= 0 || box.h <= 0)
                    continue;
                if (w.item !== "deep" && !follows(w)) {
                    const edge = seek(w, box, taken, s);
                    if (edge) {
                        box.x = edge.x;
                        box.y = edge.y;
                    }
                    const at = Apart.apart(box, taken, {
                        x: step,
                        y: roof,
                        w: s.width - 2 * step,
                        h: s.height - roof - step
                    }, step);
                    out[w.id] = Qt.rect(at.x - p, at.y - p, r.width, r.height);
                    box.x = at.x;
                    box.y = at.y;
                }
                taken.push(box);
            }
        }
        return out;
    }
    function rect(id) {
        return places[id] ?? wanted(id, places);
    }
    // The part of it that has something in it.
    function content(id) {
        const r = rect(id), p = pad(find(id) ?? {
            item: id
        });
        return Qt.rect(r.x + p, r.y + p, r.width - 2 * p, r.height - 2 * p);
    }
    // Where it was put, a drag included. `done`: those that have their place already.
    function wanted(id, done) {
        if (id === "deep")
            return selected.includes(id) ? DeepClock.rect(drag.x, drag.y) : DeepClock.rect();
        let w = find(id);
        const s = w ? screenFor(w.screen) : null, [sw, sh] = sizes[id] ?? [0, 0];
        if (!s)
            return Qt.rect(0, 0, 0, 0);
        if (follows(w)) {
            if (w.item === "media") {
                const c = done[clockOf(w).id] ?? wanted(clockOf(w).id, done), below = c.y + c.height - step / 2;
                return Qt.rect(pixel(c.x, sw, s.width, 0), below + sh < s.height ? below : Math.max(roof, c.y - sh), sw, sh);
            }
            const d = done["deep"] ?? wanted("deep", done), under = d.y + d.height + step;
            return Qt.rect(pixel(d.x + 0.02 * d.height, sw, s.width, step), under + sh < s.height ? under : Math.max(roof, d.y - sh - step), sw, sh);
        }
        if (selected.includes(id))
            w = moved(w, drag.x, drag.y);
        return Qt.rect(pixel(w.x, sw, s.width, step), pixel(w.y, sh, s.height, roof), sw, sh);
    }
    function on(screen) {
        const here = list.filter(w => screenFor(w.screen)?.name === screen?.name && !follows(w));
        // The big clock is not in the list: its place belongs to the wallpaper. It is under the cards.
        return DeepClock.on && DeepClock.screen.name === screen?.name ? [
            {
                id: "deep",
                item: "deep"
            }
        ].concat(here) : here;
    }
    // The widget under a point, the ones a box touches.
    function hit(screen, x, y) {
        return on(screen).map(w => w.id).filter(id => {
            const r = rect(id);
            return x >= r.x && x <= r.x + r.width && y >= r.y && y <= r.y + r.height;
        }).pop() ?? "";
    }
    // Those that a box on the whole desktop touches.
    function within(box) {
        return [].concat(...screens.map(s => on(s).map(w => w.id).filter(id => {
                const r = rect(id), x = box.x - s.x, y = box.y - s.y;
                return r.x < x + box.width && r.x + r.width > x && r.y < y + box.height && r.y + r.height > y;
            })));
    }

    function save(next) {
        Config.widgets = next.map(w => Object.assign({
                item: w.item,
                screen: w.screen,
                x: w.x,
                y: w.y
            }, w.layer ? {
                layer: w.layer
            } : {}));
    }
    function drop() {
        const by = Qt.point(drag.x, drag.y); // a copy: `drag` itself would follow the reset below
        const next = list.map(w => selected.includes(w.id) ? moved(w, by.x, by.y) : w);
        drag = Qt.point(0, 0);
        if (!by.x && !by.y)
            return;
        if (selected.includes("deep"))
            DeepClock.move(by.x, by.y);
        if (selected.some(id => id !== "deep"))
            save(next);
    }
    function nudge(dx, dy) {
        if (selected.includes("deep"))
            DeepClock.move(dx * step, dy * step);
        save(list.map(w => selected.includes(w.id) ? moved(w, dx * step, dy * step) : w));
    }
    function remove() {
        const gone = selected;
        selected = [];
        if (gone.includes("deep"))
            DeepClock.set({
                layer: "off"
            });
        save(list.filter(w => !gone.includes(w.id)));
    }
    // Adds the widget to the screen, or takes it away.
    function toggle(item, screen) {
        // What follows the clock is there too.
        const there = list.filter(w => w.item === item && screenFor(w.screen)?.name === screen?.name).map(w => w.id);
        selected = [];
        if (there.length) {
            save(list.filter(w => !there.includes(w.id)));
            return;
        }
        save(list.concat({
            item,
            screen: Shale.isPrimary(screen.name) ? "primary" : screen.name,
            x: Math.round(screen.width / 2 / step - 14) * step,
            y: Math.round(screen.height / 2 / step - 8) * step
        }));
        selected = [list.filter(w => w.item === item).pop().id];
    }
    // Adds a widget with its corner at a point of the screen, or in the first corner.
    function put(item, screen, at) {
        save(list.concat({
            item,
            screen: Shale.isPrimary(screen.name) ? "primary" : screen.name,
            x: at ? Math.max(step, Math.round(at.x / step) * step) : step,
            y: at ? Math.max(roof, Math.round(at.y / step) * step) : roof
        }));
    }
    // Goes to a screen, and takes the selected widgets with it.
    function toScreen(i) {
        const s = screens[i];
        if (!s)
            return;
        if (selected.length)
            save(list.map(w => selected.includes(w.id) ? Object.assign({}, w, {
                    screen: i === 0 ? "primary" : s.name
                }) : w));
        ShellState.screen = s;
    }
    function next(by, screen) {
        const here = on(screen).map(w => w.id), i = here.indexOf(selected[0]);
        if (here.length)
            selected = [here[i < 0 ? (by > 0 ? 0 : here.length - 1) : (i + by + here.length) % here.length]];
    }
}
