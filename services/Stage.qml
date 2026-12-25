pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.components

// What the living wallpaper shares over all screens: one clock, so rain that leaves one screen comes in on the next, the level that it
// follows, and the pointer over the wallpaper. It steps only while something moves: `users` counts what always does (rain), and the
// lean of the widgets (Config.parallax) steps until it has caught up with the pointer.
Singleton {
    id: root
    readonly property var effects: ["off", "weather", "rain", "snow", "mist", "smoke", "motes", "aurora"]
    readonly property int rate: Motion.reduced ? 0 : UPower.onBattery ? Config.effectRateBattery : Config.effectRate
    // One unit is this many pixels: 1/1080 of the height of the primary, the same on each screen.
    readonly property var first: Widgets.screens[0] ?? null
    readonly property real unit: Math.max(1, first?.height ?? 1080) / 1080

    property real time: 0
    property real level: 0
    property int users: 0
    signal stepped(real by)

    // The pointer: the screen it is on, where there in pixels, and how far from its middle, -1 to 1.
    property string output: ""
    property point at: Qt.point(0, 0)
    property point side: Qt.point(0, 0)
    signal pointed
    function point(screen, x, y) {
        at = Qt.point(x, y);
        side = Qt.point(2 * x / screen.width - 1, 2 * y / screen.height - 1);
        output = screen.name;
        pointed();
    }
    // Follows `side` softly, in pixels of what is nearest.
    // TEST: see components/DeepPicture.qml. The lamp follows the pointer slowly.
    readonly property var deep: Quickshell.env("LATTICE_DEEP") ? Quickshell.env("LATTICE_DEEP").split(",").map(Number) : null
    property point lamp: Qt.point(0.5, 0.5)
    readonly property real most: rate > 0 ? deep ? deep[0] : Config.parallax : 0
    property point lean: Qt.point(0, 0)
    readonly property point goal: Qt.point(-side.x * most, -side.y * most)
    readonly property bool leaning: Math.abs(goal.x - lean.x) + Math.abs(goal.y - lean.y) > 0.1
    // How much of it something has: all in front, less the deeper it is in the picture.
    function weight(layer) {
        return ({
                near: 0.7,
                subject: 0.7,
                middle: 0.45,
                far: 0.25
            })[layer] ?? 1;
    }

    // `which` is main, others or all of the screens; what goes across them is on all.
    function on(which, name) {
        return which === "main" ? Shale.isPrimary(name) : which === "others" ? !Shale.isPrimary(name) : true;
    }

    Uses {
        on: root.users > 0 && Config.effectFollows === "music"
        count: by => Audio.meterUsers += by
    }
    Uses {
        on: root.users > 0 && Config.effectFollows === "load"
        count: by => SystemStats.users += by
    }
    readonly property real target: Config.effectFollows === "music" ? (Audio.audible ? Audio.levels[0] : 0) : Config.effectFollows === "load" ? Math.max(0, ...SystemStats.loads.map(l => SystemStats.history[l.key]?.slice(-1)[0] ?? 0)) / 100 : 0.5
    Timer {
        property real last: 0
        interval: 1000 / Math.max(1, root.rate)
        repeat: true
        running: root.users > 0 && root.rate > 0 || root.leaning
        onRunningChanged: last = 0
        onTriggered: {
            const now = Date.now(), by = last ? Math.min(0.2, (now - last) / 1000) : 0;
            last = now;
            // shortcut: starts over after three hours of movement, with one jump; the shaders lose precision with a large time.
            root.time = (root.time + by) % 10800;
            root.level += (root.target - root.level) * Math.min(1, by * 6);
            const part = Math.min(1, by * 7);
            if (root.leaning)
                root.lean = Qt.point(root.lean.x + (root.goal.x - root.lean.x) * part, root.lean.y + (root.goal.y - root.lean.y) * part);
            const slow = Math.min(1, by * 4);
            root.lamp = Qt.point(root.lamp.x + ((root.side.x + 1) / 2 - root.lamp.x) * slow, root.lamp.y + ((root.side.y + 1) / 2 - root.lamp.y) * slow);
            root.stepped(by);
        }
    }

    // The effect as the editor sees it: of this picture alone when it has its own, else of all.
    readonly property string picture: Wallpapers.shown.split("/").pop()
    readonly property bool alone: Config.wallpaperEffects[picture] !== undefined
    readonly property var now: {
        const own = Config.wallpaperEffects[picture] ?? {};
        return {
            effect: own.effect ?? Config.wallpaperEffect,
            amount: own.amount ?? Config.effectAmount,
            layer: own.layer ?? Config.effectLayer
        };
    }
    function set(change) {
        if (alone) {
            Config.wallpaperEffects = Object.assign({}, Config.wallpaperEffects, {
                [picture]: Object.assign({}, Config.wallpaperEffects[picture], change)
            });
            return;
        }
        if (change.effect !== undefined)
            Config.wallpaperEffect = change.effect;
        if (change.amount !== undefined)
            Config.effectAmount = change.amount;
        if (change.layer !== undefined)
            Config.effectLayer = change.layer;
    }
    function setAlone(on) {
        const all = Object.assign({}, Config.wallpaperEffects);
        delete all[picture];
        if (on)
            all[picture] = now;
        Config.wallpaperEffects = all;
    }
}
