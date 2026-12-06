pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// Screenshot picker. The output is frozen first (grim), so menus and
// tooltips stay exactly as they were; the selection is cropped from that
// frozen frame. Drag for a region, click a window to snap to it, or take the
// whole screen. Enter = save & copy, C = copy, S = save, Esc = cancel.
// Record mode (V, or `shellctl record`) uses the same selection to start a
// wf-recorder screen recording instead.
Scope {
    id: root
    readonly property string script: Qt.resolvedUrl("../scripts/screenshot").toString().replace("file://", "")
    property string mode: "region"          // region | window | screen
    property string pending: ""
    property string tmp: ""
    property string file: ""
    property var screen: null
    property var windows: []
    readonly property var content: Shale.contentFor(screen)
    readonly property bool active: file !== "" && screen !== null
    property bool recordMode: false
    // Colour picker on the frozen frame (P): a loupe follows the pointer; a click copies the hex.
    property bool pickMode: false
    property var recordRect: null

    Connections {
        target: ShellState
        function onShotSerialChanged() {
            root.begin(ShellState.shotMode);
        }
    }
    function begin(m) {
        if (m === "cancel")
            return cancel();
        if (freezer.running || active || delay.running)
            return;
        // Open panels stay open, so shell components can be captured too.
        screen = ShellState.screenOr(null);
        recordMode = m === "record";
        pickMode = m === "pick";
        pending = recordMode || pickMode ? "region" : m || "region";
        delay.start();
    }
    function cancel() {
        pickMode = false;
        if (file)
            Quickshell.execDetached(["rm", "-f", "--", file]);
        file = "";
    }
    // Start recording once the picker overlay is gone, so it isn't recorded.
    Timer {
        id: recordStart
        interval: 250
        onTriggered: {
            const r = root.recordRect;
            if (r)
                Recorder.start(r.x, r.y, r.width, r.height);
            root.recordRect = null;
        }
    }
    Timer {
        id: delay
        interval: 60
        onTriggered: {
            if (root.pending === "full") {
                Quickshell.execDetached([root.script, "full", "both", root.screen.name]);
                return;
            }
            root.tmp = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/shell-freeze-" + Date.now() + ".png";
            freezer.command = [root.script, "freeze", root.screen.name, root.tmp];
            freezer.running = true;
            windowQuery.running = true;
        }
    }
    Process {
        id: freezer
        onExited: code => {
            if (code === 0) {
                root.mode = root.pending;
                root.file = root.tmp;
            }
        }
    }
    Process {
        id: windowQuery
        command: [Qt.resolvedUrl("../scripts/shalec").toString().replace("file://", ""), "query", "--windows"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const output = Shale.outputs.find(o => o.connector === root.screen?.name);
                    root.windows = JSON.parse(text).filter(w => w.visible && (!output || w.monitor?.id === output.id)).map(w => ({
                                title: w.title,
                                appId: w.app_id,
                                x: w.rectangle.x - (root.screen?.x ?? 0) - root.content.x,
                                y: w.rectangle.y - (root.screen?.y ?? 0) - root.content.y,
                                width: w.rectangle.width,
                                height: w.rectangle.height
                            }));
                } catch (e) {
                    root.windows = [];
                }
            }
        }
    }

    LazyLoader {
        active: root.active
        PanelWindow {
            id: win
            screen: root.screen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            color: "black"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-screenshot"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            property var sel: root.mode === "screen" ? full : null
            readonly property var full: ({
                    x: 0,
                    y: 0,
                    width: width,
                    height: height
                })
            property var hover: null
            property bool dragging: false
            property point origin
            // Editing an existing selection: "move", or the edges being
            // dragged ("l", "r", "t", "b" and corner pairs like "tl").
            property string grab: ""
            property var grabStart: null
            function grabAt(x, y) {
                const r = sel;
                if (!r || root.mode === "screen" && r === full)
                    return "";
                const near = 10;
                const l = Math.abs(x - r.x) < near, rr = Math.abs(x - (r.x + r.width)) < near;
                const t = Math.abs(y - r.y) < near, b = Math.abs(y - (r.y + r.height)) < near;
                const inX = x > r.x - near && x < r.x + r.width + near, inY = y > r.y - near && y < r.y + r.height + near;
                let g = "";
                if (t && inX)
                    g += "t";
                else if (b && inX)
                    g += "b";
                if (l && inY)
                    g += "l";
                else if (rr && inY)
                    g += "r";
                if (!g && x > r.x && x < r.x + r.width && y > r.y && y < r.y + r.height)
                    g = "move";
                return g;
            }
            function cursorFor(g) {
                if (g === "move")
                    return Qt.SizeAllCursor;
                if (g === "tl" || g === "br")
                    return Qt.SizeFDiagCursor;
                if (g === "tr" || g === "bl")
                    return Qt.SizeBDiagCursor;
                if (g === "l" || g === "r")
                    return Qt.SizeHorCursor;
                if (g === "t" || g === "b")
                    return Qt.SizeVerCursor;
                return root.mode === "region" ? Qt.CrossCursor : Qt.PointingHandCursor;
            }
            function applyGrab(x, y) {
                const s = grabStart, dx = x - origin.x, dy = y - origin.y;
                let x1 = s.x, y1 = s.y, x2 = s.x + s.width, y2 = s.y + s.height;
                if (grab === "move") {
                    const nx = Math.max(0, Math.min(width - s.width, s.x + dx)), ny = Math.max(0, Math.min(height - s.height, s.y + dy));
                    sel = {
                        x: nx,
                        y: ny,
                        width: s.width,
                        height: s.height
                    };
                    return;
                }
                if (grab.includes("l"))
                    x1 += dx;
                if (grab.includes("r"))
                    x2 += dx;
                if (grab.includes("t"))
                    y1 += dy;
                if (grab.includes("b"))
                    y2 += dy;
                x1 = Math.max(0, Math.min(width, x1));
                x2 = Math.max(0, Math.min(width, x2));
                y1 = Math.max(0, Math.min(height, y1));
                y2 = Math.max(0, Math.min(height, y2));
                sel = {
                    x: Math.min(x1, x2),
                    y: Math.min(y1, y2),
                    width: Math.abs(x2 - x1),
                    height: Math.abs(y2 - y1)
                };
            }
            readonly property var shown: dragging || sel ? sel : hover
            readonly property bool chosen: !dragging && sel !== null

            function windowAt(x, y) {
                let best = null;
                for (const w of root.windows)
                    if (x >= w.x && y >= w.y && x < w.x + w.width && y < w.y + w.height && (!best || w.width * w.height < best.width * best.height))
                        best = w;
                return best;
            }
            function confirm(action) {
                const r = sel || hover;
                if (!r)
                    return;
                const scale = frozen.implicitWidth / root.screen.width;
                const x = Math.max(0, Math.round((r.x + root.content.x) * scale)), y = Math.max(0, Math.round((r.y + root.content.y) * scale));
                const w = Math.min(frozen.implicitWidth - x, Math.round(r.width * scale));
                const h = Math.min(frozen.implicitHeight - y, Math.round(r.height * scale));
                if (w < 2 || h < 2)
                    return;
                Quickshell.execDetached([root.script, "finish", root.file, x, y, w, h, action]);
                root.file = "";
            }
            // Region in global logical coordinates, as wf-recorder expects.
            function record() {
                const r = sel || hover;
                if (!r || r.width < 8 || r.height < 8)
                    return;
                root.recordRect = {
                    x: (root.screen?.x ?? 0) + root.content.x + r.x,
                    y: (root.screen?.y ?? 0) + root.content.y + r.y,
                    width: r.width,
                    height: r.height
                };
                root.cancel();
                recordStart.start();
            }
            function setMode(m) {
                root.mode = m;
                sel = m === "screen" ? full : null;
            }

            Image {
                id: frozen
                x: -root.content.x
                y: -root.content.y
                width: root.screen?.width ?? 1
                height: root.screen?.height ?? 1
                source: root.file ? "file://" + root.file : ""
                cache: false
                smooth: true
            }

            Item {
                anchors.fill: parent
                readonly property var r: win.shown ?? {
                    x: 0,
                    y: 0,
                    width: 0,
                    height: 0
                }
                readonly property color shade: Qt.rgba(0, 0, 0, 0.5)
                Rectangle {
                    color: parent.shade
                    width: parent.width
                    height: parent.r.y
                }
                Rectangle {
                    color: parent.shade
                    y: parent.r.y + parent.r.height
                    width: parent.width
                    height: parent.height - y
                }
                Rectangle {
                    color: parent.shade
                    y: parent.r.y
                    width: parent.r.x
                    height: parent.r.height
                }
                Rectangle {
                    color: parent.shade
                    x: parent.r.x + parent.r.width
                    y: parent.r.y
                    width: parent.width - x
                    height: parent.r.height
                }
            }

            Rectangle {
                id: outline
                visible: win.shown !== null
                property var r: win.shown ?? win.full
                x: r.x
                y: r.y
                width: r.width
                height: r.height
                color: "transparent"
                radius: 4
                border.width: 2
                border.color: Colors.accent
                Behavior on x {
                    enabled: !win.dragging && win.grab === ""
                    Anim {
                        duration: Motion.moderate1
                    }
                }
                Behavior on y {
                    enabled: !win.dragging && win.grab === ""
                    Anim {
                        duration: Motion.moderate1
                    }
                }
                Behavior on width {
                    enabled: !win.dragging && win.grab === ""
                    Anim {
                        duration: Motion.moderate1
                    }
                }
                Behavior on height {
                    enabled: !win.dragging && win.grab === ""
                    Anim {
                        duration: Motion.moderate1
                    }
                }
                // Corner and edge handles; drag them to resize.
                Repeater {
                    model: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]]
                    Rectangle {
                        required property var modelData
                        visible: win.chosen
                        width: 12
                        height: 12
                        radius: 6
                        color: Colors.accent
                        border.width: 2
                        border.color: Colors.ground
                        x: outline.width * modelData[0] - 6
                        y: outline.height * modelData[1] - 6
                    }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.y > 40 ? -height - 8 : 8
                    width: sizeLabel.implicitWidth + 16
                    height: 24
                    radius: 12
                    color: Colors.ground
                    Label {
                        id: sizeLabel
                        anchors.centerIn: parent
                        readonly property real scale: frozen.implicitWidth / Math.max(1, win.width)
                        text: (!win.sel && win.hover ? (win.hover.appId + " · ") : "") + Math.round(outline.r.width * scale) + " × " + Math.round(outline.r.height * scale)
                        font.pixelSize: Theme.textSmall
                        font.family: Theme.mono
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: win.cursorFor(win.grab || hoverGrab)
                property string hoverGrab: ""
                onPositionChanged: e => {
                    if (pressed && win.grab) {
                        win.applyGrab(e.x, e.y);
                        return;
                    }
                    if (!pressed)
                        hoverGrab = win.chosen ? win.grabAt(e.x, e.y) : "";
                    if (pressed && root.mode === "region") {
                        if (!win.dragging && Math.hypot(e.x - win.origin.x, e.y - win.origin.y) > 4)
                            win.dragging = true;
                        if (win.dragging)
                            win.sel = {
                                x: Math.min(e.x, win.origin.x),
                                y: Math.min(e.y, win.origin.y),
                                width: Math.abs(e.x - win.origin.x),
                                height: Math.abs(e.y - win.origin.y)
                            };
                    } else if (!win.sel && root.mode !== "screen") {
                        win.hover = win.windowAt(e.x, e.y);
                    }
                }
                onPressed: e => {
                    win.origin = Qt.point(e.x, e.y);
                    const g = win.chosen ? win.grabAt(e.x, e.y) : "";
                    if (g) {
                        win.grab = g;
                        win.grabStart = Object.assign({}, win.sel);
                        return;
                    }
                    if (root.mode === "region")
                        win.sel = null;
                }
                onReleased: e => {
                    if (win.grab) {
                        win.grab = "";
                        // Editing a window or whole-screen pick makes it a region.
                        if (root.mode !== "region")
                            root.mode = "region";
                        return;
                    }
                    if (win.dragging) {
                        win.dragging = false;
                        return;
                    }
                    if (root.mode === "screen")
                        return;
                    const w = win.windowAt(e.x, e.y);
                    win.sel = w ? {
                        x: w.x,
                        y: w.y,
                        width: w.width,
                        height: w.height
                    } : win.full;
                    win.hover = null;
                }
                onDoubleClicked: root.recordMode ? win.record() : win.confirm("both")
            }

            // Over the selection area while picking a colour.
            MouseArea {
                id: picker
                anchors.fill: parent
                visible: root.pickMode
                hoverEnabled: true
                cursorShape: Qt.CrossCursor
                onClicked: e => {
                    const x = Math.round(e.x + root.content.x);
                    const y = Math.round(e.y + root.content.y);
                    pickProc.command = ["magick", root.file, "-format", `%[hex:p{${x},${y}}]`, "info:"];
                    pickProc.running = true;
                }
                // Loupe: 15 x 15 pixels of the frozen frame, 8 times larger, no smoothing.
                Rectangle {
                    visible: picker.containsMouse
                    x: Math.min(picker.width - width - 8, picker.mouseX + 24)
                    y: Math.min(picker.height - height - 8, picker.mouseY + 24)
                    width: 124
                    height: 124
                    radius: Theme.radiusPanel
                    color: Colors.ground
                    clip: true
                    ShaderEffectSource {
                        anchors.fill: parent
                        anchors.margins: 2
                        sourceItem: frozen
                        sourceRect: Qt.rect(picker.mouseX + root.content.x - 7, picker.mouseY + root.content.y - 7, 15, 15)
                        smooth: false
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 9
                        height: 9
                        color: "transparent"
                        border.width: 1
                        border.color: Colors.accent
                    }
                }
            }
            Process {
                id: pickProc
                stdout: StdioCollector {
                    onStreamFinished: {
                        const hex = "#" + text.trim().slice(0, 6).toLowerCase();
                        if (hex.length !== 7)
                            return;
                        Quickshell.execDetached(["wl-copy", "--", hex]);
                        Quickshell.execDetached(["notify-send", "-a", "Lattice", "Colour copied", hex]);
                        root.pickMode = false;
                        root.cancel();
                    }
                }
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: win.sel && root.mode === "region" ? (win.sel = null) : root.cancel()
                Keys.onReturnPressed: root.recordMode ? win.record() : win.confirm("both")
                Keys.onEnterPressed: root.recordMode ? win.record() : win.confirm("both")
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_P)
                        root.pickMode = !root.pickMode;
                    else if (e.key === Qt.Key_V)
                        root.recordMode = !root.recordMode;
                    else if (root.recordMode)
                        return;
                    else if (e.key === Qt.Key_C)
                        win.confirm("copy");
                    else if (e.key === Qt.Key_S)
                        win.confirm("save");
                    else if (e.key === Qt.Key_R)
                        win.setMode("region");
                    else if (e.key === Qt.Key_W)
                        win.setMode("window");
                    else if (e.key === Qt.Key_F || e.key === Qt.Key_Space)
                        win.setMode("screen");
                }
            }

            Rectangle {
                id: toolbar
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - height - 28
                width: bar.implicitWidth + 16
                height: 56
                radius: 28
                color: Colors.ground
                border.color: Colors.rule
                opacity: win.dragging ? 0.25 : 1
                Behavior on opacity {
                    Anim {
                        duration: Motion.moderate1
                    }
                }
                // Keep clicks on the toolbar from starting a selection.
                MouseArea {
                    anchors.fill: parent
                }
                RowLayout {
                    id: bar
                    anchors.centerIn: parent
                    spacing: 4
                    Repeater {
                        model: [
                            {
                                id: "region",
                                icon: "󰩭",
                                tip: "Region · R"
                            },
                            {
                                id: "window",
                                icon: "󰖲",
                                tip: "Window · W"
                            },
                            {
                                id: "screen",
                                icon: "󰍹",
                                tip: "Screen · F"
                            }
                        ]
                        IconButton {
                            required property var modelData
                            implicitWidth: 40
                            implicitHeight: 40
                            icon: modelData.icon
                            checked: root.mode === modelData.id
                            tooltip: modelData.tip
                            onClicked: win.setMode(modelData.id)
                        }
                    }
                    Rectangle {
                        implicitWidth: 1
                        implicitHeight: 26
                        color: Colors.rule
                        Layout.leftMargin: 6
                        Layout.rightMargin: 6
                    }
                    IconButton {
                        implicitWidth: 40
                        implicitHeight: 40
                        icon: "󰏘"
                        checked: root.pickMode
                        tooltip: "Pick a colour · P"
                        onClicked: root.pickMode = !root.pickMode
                    }
                    IconButton {
                        implicitWidth: 40
                        implicitHeight: 40
                        icon: "videocam"
                        checked: root.recordMode
                        tooltip: root.recordMode ? "Back to screenshot · V" : "Record video · V"
                        onClicked: root.recordMode = !root.recordMode
                    }
                    ActionButton {
                        visible: root.recordMode
                        implicitHeight: 40
                        style: "filled"
                        color: Colors.red
                        icon: "videocam"
                        text: "Start recording"
                        enabled: win.sel !== null || win.hover !== null
                        onClicked: win.record()
                    }
                    IconButton {
                        visible: !root.recordMode
                        implicitWidth: 40
                        implicitHeight: 40
                        icon: "󰆏"
                        tooltip: "Copy · C"
                        enabled: win.sel !== null || win.hover !== null
                        onClicked: win.confirm("copy")
                    }
                    IconButton {
                        visible: !root.recordMode
                        implicitWidth: 40
                        implicitHeight: 40
                        icon: "󰆓"
                        tooltip: "Save · S"
                        enabled: win.sel !== null || win.hover !== null
                        onClicked: win.confirm("save")
                    }
                    ActionButton {
                        visible: !root.recordMode
                        implicitHeight: 40
                        style: "filled"
                        icon: "󰄄"
                        text: "Save & copy"
                        enabled: win.sel !== null || win.hover !== null
                        onClicked: win.confirm("both")
                    }
                    IconButton {
                        implicitWidth: 40
                        implicitHeight: 40
                        icon: "󰅖"
                        tooltip: "Cancel · Esc"
                        onClicked: root.cancel()
                    }
                }
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: toolbar.top
                anchors.bottomMargin: 10
                visible: !win.chosen && !win.dragging
                text: (root.recordMode ? "Recording · " : "") + (win.chosen && root.mode !== "screen" ? "Drag the dots to resize · drag inside to move · Enter to " + (root.recordMode ? "record" : "capture") : root.mode === "region" ? "Drag to select · click a window to snap to it" : root.mode === "window" ? "Click a window" : "Enter to " + (root.recordMode ? "record" : "capture") + " the whole screen")
                color: "white"
                style: Text.Outline
                styleColor: Qt.rgba(0, 0, 0, 0.6)
            }
        }
    }
}
