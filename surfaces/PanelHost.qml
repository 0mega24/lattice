pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.components

// Shows the open panel. Container transform: the panel grows out of the
// control that opened it (ShellState.origin) and shrinks back into it.
// Moving to another panel morphs the frame to the new size.
Item {
    id: root
    required property string panel
    property var screen: null

    // The panel the frame shows; it outlives `panel` until the close finishes.
    property string shown: ""
    property real t: 0 // 0 = the origin, 1 = fully open

    readonly property var components: ({
            controls: controlsC,
            polkit: polkitC,
            dashboard: dashboardC,
            settings: settingsC,
            desktop: desktopC,
            traymenu: trayC,
            dock: dockC,
            shortcut: shortcutC,
            wallpapers: wallpapersC
        })

    readonly property real contentW: loader.item?.implicitWidth ?? 0
    readonly property real contentH: loader.item?.implicitHeight ?? 0
    // The center the panel hangs from: its control, or without one (opened by
    // a key) the right group.
    readonly property real anchorX: ShellState.origin.width > 0 ? ShellState.origin.x + ShellState.origin.width / 2 : width - Theme.barInset - contentW / 2
    // The wallpaper ribbon has no frame: it slides in from the right edge and has its gap (pickerGap) in itself, as tall as the screen.
    readonly property bool atEdge: shown === "wallpapers"
    // The ribbon is of pieces of glass with no frame around them: it takes the whole window and grows out of the bar.
    readonly property var solo: ["controls", "dashboard"]
    readonly property bool loose: solo.includes(shown)
    // What the bar and the island must know: how far the ribbon is out, and where it begins.
    readonly property real out: shown === "controls" && !ShellState.alone ? t : 0
    readonly property real reach: shown === "controls" && !ShellState.alone ? loader.item?.start ?? width : width
    // How far the island has opened into the dashboard.
    readonly property real band: shown === "dashboard" ? t : 0
    property Item bar
    property Item island
    // Its pieces come out of the edges of the screen, and it draws them itself.
    readonly property bool whole: shown === "settings" || shown === "polkit"
    // How far the screen has stepped back: the bar goes too.
    readonly property real veiled: shown === "polkit" ? t : 0
    readonly property bool bare: atEdge || loose || whole
    // The desktop menu opens at the pointer, kept on screen.
    readonly property bool atPointer: shown === "desktop" || shown === "shortcut"
    // That of the dock stands on it.
    readonly property bool atDock: shown === "dock"
    readonly property real wantX: atEdge ? width - contentW : loose || whole ? 0 : atPointer ? Math.max(Theme.barInset, Math.min(width - contentW - Theme.barInset, ShellState.origin.x)) : Math.max(Theme.barInset, Math.min(width - contentW - Theme.barInset, anchorX - contentW / 2))
    readonly property real wantY: bare ? 0 : atDock ? ShellState.origin.y - contentH : atPointer ? Math.max(Theme.barHeight + Theme.barInset, Math.min(height - contentH - Theme.barInset, ShellState.origin.y)) : Theme.barHeight + Theme.barInset
    property real targetX: wantX
    property real targetY: wantY
    property real targetW: contentW
    property real targetH: contentH
    // A panel opened by a key has no control: it grows from a line at its own top.
    readonly property rect originRect: loose || whole ? Qt.rect(wantX, wantY, contentW, contentH) : atEdge ? Qt.rect(width, wantY, contentW, contentH) : atPointer ? Qt.rect(wantX, wantY, 80, 2) : ShellState.origin.width > 0 ? ShellState.origin : Qt.rect(wantX + contentW / 2 - 40, wantY, 80, 2)

    Behavior on targetX {
        enabled: root.t === 1
        NumberAnimation {
            duration: Motion.moderate2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.standard
        }
    }
    Behavior on targetY {
        enabled: root.t === 1
        NumberAnimation {
            duration: Motion.moderate2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.standard
        }
    }
    Behavior on targetW {
        enabled: root.t === 1
        NumberAnimation {
            duration: Motion.moderate2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.standard
        }
    }
    Behavior on targetH {
        enabled: root.t === 1
        NumberAnimation {
            duration: Motion.moderate2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.standard
        }
    }

    onPanelChanged: {
        if (panel === "") {
            closeAnim.restart();
            return;
        }
        // Those that grow out of the bar go back into it before the next one comes.
        if (shown !== "" && t > 0 && shown !== panel && (loose || solo.includes(panel))) {
            openAnim.stop();
            closeAnim.restart();
            return;
        }
        if (shown !== "" && t > 0) {
            shown = panel;
            // The old panel was still closing: turn back, or the new one shrinks away with it.
            if (closeAnim.running) {
                closeAnim.stop();
                openAnim.restart();
            }
        } else {
            shown = panel;
            closeAnim.stop();
            openAnim.restart();
        }
    }
    NumberAnimation {
        id: openAnim
        target: root
        property: "t"
        to: 1
        duration: root.bare ? Motion.slow1 : Motion.moderate2
        easing.type: Easing.BezierSpline
        easing.bezierCurve: root.loose ? Motion.expressive : Motion.enter
    }
    SequentialAnimation {
        id: closeAnim
        NumberAnimation {
            target: root
            property: "t"
            to: 0
            // Quick where another panel waits for its place: no key is heard in between.
            duration: root.bare && root.panel === "" ? Motion.moderate2 : Motion.fast2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.loose ? Motion.expressive : Motion.exit
        }
        ScriptAction {
            script: {
                root.shown = root.panel;
                if (root.shown !== "")
                    openAnim.restart();
            }
        }
    }

    // From the one piece to the whole ribbon: it comes out of the bar as when it is opened.
    Connections {
        target: ShellState
        function onAloneChanged() {
            if (root.panel === "controls" && root.shown === "controls" && !ShellState.alone) {
                root.t = 0;
                openAnim.restart();
            }
        }
    }

    function handleKey(event) {
        return root.t > 0 && shown === panel && loader.item?.handleKey ? loader.item.handleKey(event) : false;
    }

    function handleRelease(event) {
        loader.item?.handleRelease?.(event);
    }

    // What it takes of the desktop. A menu about the desktop, its widgets or a password takes nothing.
    Covers {
        name: "panel"
        screen: root.screen
        on: root.shown !== "" && root.panel !== "" && !["desktop", "shortcut", "widgets", "polkit"].includes(root.shown)
        area: loader.item?.covers ?? Qt.rect(root.wantX, root.wantY, root.contentW, root.contentH)
    }
    visible: shown !== ""

    function lerp(a, b) {
        return a + (b - a) * t;
    }
    Rectangle {
        id: frame
        x: root.lerp(root.originRect.x, root.targetX)
        y: root.lerp(root.originRect.y, root.targetY)
        width: root.lerp(root.originRect.width, root.targetW)
        height: root.lerp(root.originRect.height, root.targetH)
        radius: root.bare ? 0 : root.lerp(Math.min(Theme.radiusRow, root.originRect.height / 2), Theme.radiusPiece)
        color: root.bare ? "transparent" : Colors.glassBand
        // The ribbon opens its picture to the left, out of its own width.
        clip: !root.bare
        opacity: root.loose || root.whole ? 1 : Math.min(1, root.t * 4)
        // Clicks inside the panel must not reach the outside-click catcher.
        MouseArea {
            anchors.fill: parent
            enabled: !root.loose && !root.whole
        }
        Loader {
            id: loader
            x: root.atEdge ? 0 : root.targetX - frame.x
            y: root.targetY - frame.y
            width: root.contentW
            sourceComponent: root.components[root.shown] ?? null
            // Rows fade in over the last 40% of the grow.
            opacity: root.bare ? 1 : Math.max(0, (root.t - 0.6) / 0.4)
        }
    }

    Component {
        id: controlsC
        Ribbon {
            implicitWidth: root.width
            implicitHeight: root.height
            height: root.height
            shown: root.t
            bar: root.bar
        }
    }
    Component {
        id: polkitC
        PolkitPanel {
            implicitWidth: root.width
            implicitHeight: root.height
            height: root.height
            shown: root.t
        }
    }
    Component {
        id: settingsC
        Settings {
            implicitWidth: root.width
            implicitHeight: root.height
            height: root.height
            shown: root.t
            band: root.bar?.band ?? false
        }
    }
    Component {
        id: trayC
        TrayMenu {
            room: root.height
        }
    }
    Component {
        id: dockC
        DockMenu {
            room: root.height
        }
    }
    Component {
        id: shortcutC
        ShortcutMenu {
            room: root.height
        }
    }
    Component {
        id: desktopC
        DesktopMenu {
            room: root.height
        }
    }
    Component {
        id: wallpapersC
        WallpapersPanel {
            screenW: root.width
            screenH: root.height
            shown: root.t
        }
    }
    Component {
        id: dashboardC
        Dashboard {
            implicitWidth: root.width
            implicitHeight: root.height
            height: root.height
            shown: root.t
            solid: root.bar?.band ?? false
            island: root.island
        }
    }
}
