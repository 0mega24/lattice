pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// How busy the machine was in the last 80 s, as a landscape on the wallpaper: its area is behind the wallpaper's subject, its line in
// front. By depth it is three, one behind another: the processor behind what is near in the picture, the graphics behind the middle, the
// memory behind the far layer. A band and not a whole screen, for the memory; it redraws once per reading, every 2 s.
PanelWindow {
    id: win
    required property var modelData
    readonly property string name: modelData.name
    readonly property bool open: Config.loadLayer !== "off" && (Widgets.editing || Config.desktopWidgets === "always" || (Config.desktopWidgets === "desktop" && !Shale.coveredOn(name)))
    readonly property bool deep: Config.loadLayer === "depth"
    // With other pictures on the side screens there is nothing to go behind.
    readonly property bool layered: DeepClock.shownOn(name)
    readonly property real peak: Math.max(...ranges.map(r => r[3]))
    // Where a layer ends upwards, less a little: its landscape rises from behind it. A layer that is nowhere wide has none.
    function edge(name) {
        const covers = layered ? DeepClock.covers(modelData)[name] : null, step = 1 / 48;
        let y = 1;
        while (covers && y > 0.2 && covers(0, y - step, 1, y) > 0.55)
            y -= step;
        return covers && y < 1 && y > 0.2 ? 1 - y - 0.03 : Config.loadBase;
    }
    // Across: one graph over all screens, from the left edge of the desktop to the right one.
    readonly property var strip: {
        if (Config.loadScreens !== "across")
            return [0, 1];
        const all = Quickshell.screens, west = Math.min(...all.map(s => s.x)), wide = Math.max(...all.map(s => s.x + s.width)) - west;
        return [(modelData.x - west) / modelData.width, wide / modelData.width];
    }

    screen: modelData
    // At once, not with its first reading: the clock, which opens after it, lies on top.
    visible: open || face.opacity > 0
    implicitHeight: Math.max(1, Math.round(modelData.height * Math.min(1, peak + Config.loadHeight)))
    anchors {
        left: true
        right: true
        bottom: true
    }
    color: "transparent"
    mask: Region {}
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "quickshell-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Uses {
        on: win.open
        count: by => SystemStats.users += by
    }

    // The highest of some readings at each point, the first one until there are 80 s of them.
    function busiest(keys) {
        const all = keys.map(k => SystemStats.history[k] ?? []), n = SystemStats.points;
        return all.some(h => h.length > 1) ? Array.from({
            length: n
        }, (_, i) => Math.max(0, ...all.map(h => h[Math.max(0, h.length - n + i)] ?? 0))) : [];
    }
    // From the back to the front: what it shows, its name, its layer, how high it starts and how much paler it is.
    readonly property var ranges: {
        const gpus = SystemStats.loads.map(l => l.key).filter(k => k !== "cpu");
        if (!deep)
            return [[Config.loadSource === "processor" ? ["cpu"] : ["cpu"].concat(gpus), "", Config.loadLayer, Config.loadBase, 0]];
        const here = DeepClock.names.filter(n => DeepClock.cuts[n]), at = i => here[Math.min(i, here.length - 1)] ?? "subject";
        const front = Math.max(0.12, edge(at(0))), middle = Math.max(front + 0.06, edge(at(1))), back = Math.max(middle + 0.06, edge(at(2)));
        return [[["ram"], Tr.t("load.memory"), at(2), back, 0.5], [gpus, Tr.t("load.graphics"), at(1), middle, 0.25], [["cpu"], Tr.t("load.processor"), at(0), front, 0]].filter(r => r[0].length);
    }

    Item {
        id: face
        anchors.fill: parent
        readonly property bool filled: (SystemStats.history.cpu ?? []).length > 1
        opacity: win.open && filled && !Wallpapers.changing ? 1 : 0
        Behavior on opacity {
            id: step
            StepBack {
                comes: step.targetValue > 0
            }
        }
        Repeater {
            // By number: a new list with each reading would build them again.
            model: win.ranges.length
            LoadRange {
                required property int index
                readonly property var what: win.ranges[index] ?? [[], "", "", 0, 0]
                anchors.fill: parent
                values: win.busiest(what[0])
                words: Config.loadNames ? what[1] : ""
                by: DeepClock.mapOf(what[2])
                behind: win.layered && what[2] !== "front"
                sunk: win.deep
                base: what[3]
                tone: Colors.blend(Colors.accent, Colors.wallInk, what[4])
                screen: win.modelData
                from: win.strip[0]
                span: win.strip[1]
            }
        }
    }
}
