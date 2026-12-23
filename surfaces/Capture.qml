pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// Colour picker and the instant full-screen capture. The picker freezes the output (grim); a
// loupe follows the pointer and a click copies the hex. Regions, windows and recordings are the
// capture tool's (capture/).
Scope {
    id: root
    readonly property string script: Qt.resolvedUrl("../scripts/screenshot").toString().replace("file://", "")
    property string tmp: ""
    property string file: ""
    property var screen: null
    readonly property var content: Shale.contentFor(screen)

    Connections {
        target: ShellState
        function onShotSerialChanged() {
            root.begin(ShellState.shotMode);
        }
    }
    function begin(mode) {
        if (mode === "cancel")
            return cancel();
        if (mode !== "full" && mode !== "pick") {
            Quickshell.execDetached([Qt.resolvedUrl("../bin/latticectl").toString().replace("file://", ""), "screenshot", mode]);
            return;
        }
        if (freezer.running || file || delay.running)
            return;
        // Open panels stay open, so shell components can be captured too.
        screen = ShellState.screenOr(null);
        delay.full = mode === "full";
        delay.start();
    }
    function cancel() {
        if (file)
            Quickshell.execDetached(["rm", "-f", "--", file]);
        file = "";
    }
    Timer {
        id: delay
        property bool full
        interval: 60
        onTriggered: {
            if (full) {
                Quickshell.execDetached(["env", "SCREENSHOT_DIR=" + Config.screenshotFolder, root.script, "full", "both", root.screen.name]);
                return;
            }
            root.tmp = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/shell-freeze-" + Date.now() + ".png";
            freezer.command = [root.script, "freeze", root.screen.name, root.tmp];
            freezer.running = true;
        }
    }
    Process {
        id: freezer
        onExited: code => {
            if (code === 0)
                root.file = root.tmp;
        }
    }

    LazyLoader {
        active: root.file !== "" && root.screen !== null
        PanelWindow {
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

            MouseArea {
                id: picker
                anchors.fill: parent
                focus: true
                hoverEnabled: true
                cursorShape: Qt.CrossCursor
                Keys.onEscapePressed: root.cancel()
                onClicked: e => {
                    // The frozen frame is in device pixels.
                    const scale = frozen.implicitWidth / Math.max(1, frozen.width);
                    const x = Math.floor((e.x + root.content.x) * scale);
                    const y = Math.floor((e.y + root.content.y) * scale);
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
                        root.cancel();
                    }
                }
            }
        }
    }
}
