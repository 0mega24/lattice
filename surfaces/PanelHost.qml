pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services
import qs.theme
import qs.components

// Shows the open panel. Container transform: the panel grows out of the
// control that opened it (ShellState.origin) and shrinks back into it.
// Moving to another panel morphs the frame to the new size, and the content
// slides 24 px along a shared axis (forward left, back right).
Item {
    id: root
    required property string panel

    // The panel the frame shows; it outlives `panel` until the close finishes.
    property string shown: ""
    property real t: 0 // 0 = the origin, 1 = fully open
    property real slide: 0

    readonly property var components: ({
            controls: controlsC,
            wifi: wifiC,
            bluetooth: bluetoothC,
            audio: audioC,
            notifications: notificationsC,
            launcher: launcherC,
            polkit: polkitC,
            keys: keysC,
            dashboard: dashboardC,
            authix: authixC,
            settings: settingsC,
            tray: trayC,
            desktop: desktopC,
            wallpapers: wallpapersC
        })
    readonly property var floating: ["launcher", "polkit", "keys", "authix", "settings"]

    readonly property real contentW: loader.item?.implicitWidth ?? 0
    readonly property real contentH: loader.item?.implicitHeight ?? 0
    // Where the open panel sits: under its control, or centred when floating.
    readonly property bool isFloating: floating.includes(shown)
    // The centre the panel hangs from: its control, or without one (opened by
    // a key) the island for the dashboard and the right group for the rest.
    readonly property real anchorX: ShellState.origin.width > 0 ? ShellState.origin.x + ShellState.origin.width / 2 : shown === "dashboard" ? width / 2 : width - Theme.barInset - contentW / 2
    // The wallpaper ribbon has no frame: it slides in from the right edge and stops a little off it.
    readonly property bool atEdge: shown === "wallpapers"
    // The desktop menu opens at the pointer, kept on screen.
    readonly property bool atPointer: shown === "desktop"
    readonly property real wantX: atEdge ? width - contentW - Config.pickerGap : atPointer ? Math.max(Theme.barInset, Math.min(width - contentW - Theme.barInset, ShellState.origin.x)) : isFloating ? (width - contentW) / 2 : Math.max(Theme.barInset, Math.min(width - contentW - Theme.barInset, anchorX - contentW / 2))
    // The launcher keeps a fixed top, so it does not jump as results change; 28% puts a full list near the middle.
    readonly property real wantY: atEdge ? Config.pickerGap : atPointer ? Math.max(Theme.barHeight + Theme.barInset, Math.min(height - contentH - Theme.barInset, ShellState.origin.y)) : shown === "launcher" ? Math.round(height * 0.28) : isFloating ? (height - contentH) / 2 : Theme.barHeight + Theme.barInset
    property real targetX: wantX
    property real targetY: wantY
    property real targetW: contentW
    property real targetH: contentH
    // A panel opened by a key has no control: it grows from a line at its own top.
    readonly property rect originRect: atEdge ? Qt.rect(width, wantY, contentW, contentH) : ShellState.origin.width > 0 ? ShellState.origin : Qt.rect(wantX + contentW / 2 - 40, wantY, 80, 2)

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
        if (shown !== "" && t > 0) {
            // Shared axis: going to a child page slides left, to a parent right.
            slide = ShellState.parents[panel] === shown ? 24 : ShellState.parents[shown] === panel ? -24 : 0;
            shown = panel;
            slideAnim.restart();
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
        duration: root.atEdge ? Motion.slow1 : Motion.moderate2
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.enter
    }
    SequentialAnimation {
        id: closeAnim
        NumberAnimation {
            target: root
            property: "t"
            to: 0
            duration: Motion.fast2 + 40
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.exit
        }
        ScriptAction {
            script: root.shown = ""
        }
    }
    NumberAnimation {
        id: slideAnim
        target: root
        property: "slide"
        to: 0
        duration: Motion.moderate2
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.standard
    }

    function handleKey(event) {
        return root.t > 0 && loader.item?.handleKey ? loader.item.handleKey(event) : false;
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
        radius: root.atEdge ? 0 : root.lerp(Math.min(Theme.radiusRow, root.originRect.height / 2), Theme.radiusPanel)
        color: root.atEdge ? "transparent" : Colors.panel
        clip: true
        opacity: Math.min(1, root.t * 4)
        // Clicks inside the panel must not reach the outside-click catcher.
        MouseArea {
            anchors.fill: parent
        }
        Loader {
            id: loader
            x: root.atEdge ? 0 : root.targetX - frame.x + root.slide
            y: root.targetY - frame.y
            width: root.contentW
            sourceComponent: root.components[root.shown] ?? null
            // Rows fade in over the last 40% of the grow.
            opacity: root.atEdge ? 1 : Math.max(0, (root.t - 0.6) / 0.4) * (1 - Math.abs(root.slide) / 30)
        }
    }

    Component {
        id: controlsC
        Controls {}
    }
    Component {
        id: wifiC
        WifiPage {}
    }
    Component {
        id: bluetoothC
        BluetoothPage {}
    }
    Component {
        id: audioC
        AudioPage {}
    }
    Component {
        id: notificationsC
        NotificationsPanel {}
    }
    Component {
        id: launcherC
        Launcher {}
    }
    Component {
        id: polkitC
        PolkitPanel {}
    }
    Component {
        id: keysC
        KeysPanel {}
    }
    Component {
        id: settingsC
        Settings {}
    }
    Component {
        id: desktopC
        DesktopMenu {}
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
        id: trayC
        Item {
            implicitWidth: menu.width + 2 * Theme.gap
            implicitHeight: menu.implicitHeight + 2 * Theme.gap
            TrayPage {
                id: menu
                x: Theme.gap
                y: Theme.gap
            }
        }
    }
    Component {
        id: authixC
        AuthixPage {}
    }
    Component {
        id: dashboardC
        Panel {
            title: "dashboard"
            shortcut: "super a"
            implicitWidth: Theme.panelWide
            keys: [["1-" + dash.tabs.length, "tab"], ["tab", "next"]].concat(dash.tabName === "overview" ? [["space", "play"], ["[ ]", "track"]] : []).concat(dash.folds ? [["o", dash.unfolded ? "fold" : "all parts"]] : []).concat(dash.scrolls ? [["j k", "scroll"]] : []).concat([["esc", "close"]])
            // Tab / Shift+Tab, Left / Right and 1-6 switch tabs; on the overview, space and [ ] drive the player.
            function handleKey(event) {
                const last = dash.tabs.length - 1;
                const k = event.key;
                if (k === Qt.Key_Tab || k === Qt.Key_Right || k === Qt.Key_L)
                    ShellState.dashTab = Math.min(last, ShellState.dashTab + 1);
                else if (k === Qt.Key_Backtab || k === Qt.Key_Left || k === Qt.Key_H)
                    ShellState.dashTab = Math.max(0, ShellState.dashTab - 1);
                else if (k >= Qt.Key_1 && k <= Qt.Key_1 + last)
                    ShellState.dashTab = k - Qt.Key_1;
                else if (dash.scrolls && (k === Qt.Key_J || k === Qt.Key_Down))
                    dash.scroll(1);
                else if (dash.scrolls && (k === Qt.Key_K || k === Qt.Key_Up))
                    dash.scroll(-1);
                else if (dash.folds && k === Qt.Key_O)
                    dash.unfolded = !dash.unfolded;
                else if (dash.tabName === "overview" && Media.active && k === Qt.Key_Space)
                    Media.active.togglePlaying();
                else if (dash.tabName === "overview" && Media.active && k === Qt.Key_BracketLeft)
                    Media.active.previous();
                else if (dash.tabName === "overview" && Media.active && k === Qt.Key_BracketRight)
                    Media.active.next();
                else
                    return false;
                return true;
            }
            Dashboard {
                id: dash
            }
        }
    }
}
