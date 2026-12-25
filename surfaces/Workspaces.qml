pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components
import "../services/labels.js" as Labels

// The overview: the slices of the workspaces in the bar open into a band of leaning pictures from one side of the screen to the other,
// and the screen behind steps back. The keys of a workspace go there at once; other letters look for a window: the band is the windows
// that match then. ShellWindow keeps this window until `gone`.
PanelWindow {
    id: root
    property Item bar
    property bool asked: false
    signal gone
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-overview"
    // Given back a moment before the window goes: Shale does not give the keys to a window while a layer has them.
    WlrLayershell.keyboardFocus: asked || out ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // How far it is out of the bar, 0 to 1. The slices are gone from the bar as soon as this window shows them.
    property real shown: 0
    property bool out: false
    onAskedChanged: move()
    function move() {
        slide.stop();
        slide.to = asked ? 1 : 0;
        // One that leads to another workspace is quicker: that one shows only after it.
        slide.duration = !asked && target ? Motion.moderate2 : Motion.slow1;
        slide.start();
    }
    NumberAnimation {
        id: slide
        target: root
        property: "shown"
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.expressive
        onFinished: if (!root.asked) {
            root.out = false;
            // The bar draws its slices again before this window goes.
            rest.start();
        }
    }
    Timer {
        id: rest
        interval: 40
        onTriggered: if (!root.asked)
            root.gone()
    }
    // Starts with the first frame that is on the screen, so the movement is seen whole.
    Connections {
        target: root.contentItem.Window.window
        function onFrameSwapped() {
            if (root.out || !root.asked)
                return;
            root.out = true;
            root.move();
            Spaces.shoot();
        }
    }

    // What was chosen: a workspace or a window. Shale goes there only once this window is gone: it gives the keys back to the window
    // before when an exclusive layer goes, and that one would pull its workspace back.
    property string target: ""
    property string window: ""
    readonly property string screenName: screen?.name ?? ""
    Component.onDestruction: {
        if (window)
            Spaces.goToWindow(window);
        else if (target)
            Spaces.go(screenName, target);
    }
    function close() {
        ShellState.overview = false;
    }
    function goTo(name) {
        target = name;
        at = spaces.findIndex(s => s.name === name);
        // The slices it folds back into are those of that workspace.
        Spaces.aim(screenName, name);
        close();
    }
    function goToWindow(window) {
        goTo(window.space);
        root.window = window.id;
    }

    readonly property var spaces: Spaces.filled(screenName)
    property int at: Math.max(0, spaces.findIndex(s => s.active))
    readonly property string query: search.text.trim().toLowerCase()
    // The band is the windows that match; without any it stays with the workspaces.
    readonly property bool looks: matches.length > 0
    // Those of the current workspace first.
    readonly property var matches: query === "" ? [] : [...spaces].sort((a, b) => b.active - a.active).reduce((all, s) => all.concat(s.windows), []).filter(w => [Spaces.titleOf(w), w.app, Spaces.nameOf(w.app)].some(t => t.toLowerCase().includes(query)))
    property int hitAt: 0
    onQueryChanged: hitAt = 0
    function step(by) {
        if (looks)
            hitAt = (hitAt + by + matches.length) % matches.length;
        else
            at = (at + by + spaces.length) % spaces.length;
    }
    function enter() {
        if (looks)
            goToWindow(matches[hitAt]);
        else if (query === "" && spaces[at])
            goTo(spaces[at].name);
    }
    // The one that is on the screen while this is open.
    property string behind: ""
    Component.onCompleted: {
        behind = spaces.find(s => s.active)?.name ?? "";
    }

    readonly property real strip: Theme.barHeight + Theme.windowGap
    readonly property real upper: strip + Config.pieceGap
    readonly property real high: Math.round(height * Config.overviewSize)
    readonly property real low: Math.round(Config.launcherHeight * Config.textScale)

    // It comes first, so that it is below.
    visible: back.visible
    SpaceBack {
        id: back
        screen: root.screen
        shown: root.shown
        strip: root.bar?.visible ? root.strip : 0
        space: root.spaces.find(s => s.name === root.behind)
    }
    SpaceWall {
        id: wall
        screen: root.screen
        k: root.high / Math.max(1, screen?.height ?? 1)
        margin: Theme.tanChosen * root.high + 2
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        readonly property SpaceBand band: root.looks ? found : all
        onPositionChanged: m => {
            const at = band.hit(m.x, m.y);
            found.over = root.looks ? at : -1;
            all.over = root.looks ? -1 : at;
        }
        onExited: found.over = all.over = -1
        cursorShape: band.over >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: m => {
            const i = band.hit(m.x, m.y);
            if (i < 0)
                root.close();
            else if (i !== band.at)
                root.looks ? root.hitAt = i : root.at = i;
            else if (root.looks)
                root.enter();
            else {
                // A window in the open picture, or the workspace.
                const window = band.windowAt(m.x, m.y);
                window ? root.goToWindow(window) : root.goTo(root.spaces[i].name);
            }
        }
        property real turned: 0
        onWheel: w => {
            turned += w.angleDelta.y || w.angleDelta.x;
            if (Math.abs(turned) < 120)
                return;
            root.step(turned > 0 ? -1 : 1);
            turned = 0;
        }
    }

    // 0 the workspaces, 1 the windows that match.
    property real turn: looks ? 1 : 0
    Behavior on turn {
        Unfold {}
    }
    // The line with what is typed.
    property real typed: query === "" ? 0 : 1
    Behavior on typed {
        Unfold {}
    }
    SpaceBand {
        id: all
        anchors.fill: parent
        opacity: 1 - root.turn
        visible: opacity > 0
        wall: wall.sharp
        soft: wall.soft
        upper: root.upper
        high: root.high
        low: root.low
        shown: root.shown
        barBand: root.bar?.band ?? false
        at: root.at
        items: root.spaces.map(s => {
            // The part of the screen that the tiled windows take: the room around them would look like a wider gap.
            const tiled = s.windows.filter(w => !w.floats), low = (key, usual) => tiled.length ? Math.min(...tiled.map(w => w[key])) : usual;
            const x = low("x", 0), y = low("y", 0);
            const box = tiled.length ? Qt.size(Math.max(...tiled.map(w => w.x + w.w)) - x, Math.max(...tiled.map(w => w.y + w.h)) - y) : Qt.size(root.width, root.height);
            const windows = s.windows.map(w => Object.assign({}, w, {
                    x: w.x - x,
                    y: w.y - y
                }));
            const front = windows.find(w => w.id === s.front?.id) ?? null;
            return {
                id: s.name,
                name: s.name,
                use: s.use,
                title: s.front ? Spaces.titleOf(s.front) : "",
                note: s.windows.length === 0 ? Tr.t("overview.empty") : Tr.t("count.windows", {
                    n: s.windows.length
                }) + (s.mono ? ", " + Tr.t("overview.monocle") : ""),
                box,
                // The one with the keys is on top in monocle, those that float are above.
                windows: windows.sort((a, b) => a.floats - b.floats || (a === front) - (b === front)),
                front
            };
        })
        slot: item => {
            const at = root.bar?.spaceAt(item.id);
            return {
                x: at?.x ?? 0,
                y: (root.bar?.y ?? 0) + Theme.barInset,
                w: at?.w ?? Theme.barGroup,
                h: Theme.barGroup,
                radius: Theme.radiusCut,
                solid: false
            };
        }
    }
    SpaceBand {
        id: found
        anchors.fill: parent
        opacity: Math.min(1, 2 * root.turn) * Math.min(1, 2 * root.shown)
        visible: opacity > 0
        wall: wall.sharp
        soft: wall.soft
        upper: root.upper
        high: root.high
        low: root.low
        shown: root.turn
        at: Math.max(0, Math.min(root.hitAt, root.matches.length - 1))
        items: root.matches.map(w => {
            // A small one stands in the middle at its own size.
            const box = Qt.size(Math.max(w.w, 480), Math.max(w.h, root.high));
            const own = Object.assign({}, w, {
                x: (box.width - w.w) / 2,
                y: (box.height - w.h) / 2
            });
            return {
                id: w.id,
                name: w.space,
                use: "used",
                icons: [w.icon],
                title: Labels.bare(Spaces.titleOf(w), Spaces.nameOf(w.app)),
                short: Labels.bare(Spaces.titleOf(w), Spaces.nameOf(w.app)),
                note: Spaces.nameOf(w.app),
                box,
                windows: [own],
                front: own
            };
        })
        // Out of the picture of its workspace.
        slot: item => {
            const at = all.goals[root.spaces.findIndex(s => s.name === item.name)];
            return {
                x: at?.x ?? 0,
                y: root.upper,
                w: at?.w ?? root.width,
                h: root.high,
                radius: Theme.radiusPiece,
                solid: true
            };
        }
    }

    // What is typed, in a line below the names. It has the keys all the time.
    Item {
        x: -Theme.radiusPiece
        y: root.upper + root.high + Config.pieceGap + (root.low + Config.pieceGap) * root.typed
        width: root.width + 2 * Theme.radiusPiece
        height: root.low
        z: -1
        opacity: root.typed * Math.min(1, 2 * root.shown)
        Piece {
            anchors.fill: parent
            color: Colors.glass
        }
        Label {
            id: sign
            x: Theme.radiusPiece + 16
            height: parent.height
            text: "›"
            weight: Font.Bold
            font.pixelSize: all.letters
            color: Colors.glassBright
        }
        TextInput {
            id: search
            anchors.left: sign.right
            anchors.leftMargin: 12
            anchors.right: count.left
            anchors.rightMargin: 24
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            focus: true
            clip: true
            color: Colors.glassInk
            font.family: Theme.faces.typed.family
            font.weight: Theme.faces.typed.weight
            font.variableAxes: Theme.faces.typed.axes
            font.pixelSize: all.letters
            selectionColor: Colors.glassChosen
            selectedTextColor: Colors.glassInk
            Keys.onPressed: event => {
                const k = event.key;
                event.accepted = true;
                if (!root.asked)
                    return;
                if (k === Qt.Key_Escape)
                    root.close();
                else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                    root.enter();
                else if (k === Qt.Key_Tab || k === Qt.Key_Right || k === Qt.Key_Down)
                    root.step(1);
                else if (k === Qt.Key_Backtab || k === Qt.Key_Left || k === Qt.Key_Up)
                    root.step(-1);
                else if (text === "" && event.text.trim() === "" && k !== Qt.Key_Backspace)
                    // Space goes there as well; there is nothing to look for yet.
                    k === Qt.Key_Space && root.enter();
                else if (text === "" && root.spaces.some(s => s.name === event.text || s.name === "10" && event.text === "0"))
                    root.goTo(root.spaces.find(s => s.name === event.text)?.name ?? "10");
                else
                    event.accepted = false;
            }
        }
        Label {
            id: count
            anchors.right: parent.right
            anchors.rightMargin: Theme.radiusPiece + 20
            height: parent.height
            readonly property int most: root.spaces.reduce((n, s) => n + s.windows.length, 0)
            text: root.matches.length === 0 ? Tr.t("overview.noMatch") : Tr.t("count.of", {
                n: root.matches.length,
                all: most
            })
            font.pixelSize: search.font.pixelSize
            color: Colors.glassDim
        }
    }
}
