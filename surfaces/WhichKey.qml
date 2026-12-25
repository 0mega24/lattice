pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components
import "../services/keynames.js" as Names

// The keys that can follow while a chain of Shale waits for one: a sheet at the bottom of the focused display, from edge to edge as the
// launcher. It takes no input: Shale has the keyboard. A chain that is typed at once shows nothing.
PanelWindow {
    id: win
    readonly property var chain: Shale.session.chain
    // Stays while the sheet goes.
    property var last: null
    property bool open: false
    readonly property int letters: Math.round(Config.launcherText * Config.textScale)
    readonly property int row: Math.round(Config.controlsHeight * Config.textScale)
    onChainChanged: {
        if (!chain) {
            open = false;
            return;
        }
        last = chain;
        if (!open)
            pause.restart();
    }
    Timer {
        id: pause
        interval: 200
        onTriggered: {
            if (!win.chain)
                return;
            win.screen = ShellState.focusedScreen ?? Quickshell.screens[0];
            win.open = true;
        }
    }

    visible: face.opacity > 0
    anchors {
        bottom: true
        left: true
        right: true
    }
    margins.bottom: Config.launcherGap
    // Clear of the dock, and it takes no place from the windows itself.
    exclusionMode: ExclusionMode.Normal
    implicitHeight: Math.ceil(list.height) + 16
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-whichkey"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        id: face
        anchors.fill: parent
        opacity: win.open ? 1 : 0
        Behavior on opacity {
            Anim {
                duration: Motion.fast2
            }
        }
        Piece {
            x: -radius
            width: parent.width + 2 * radius
            height: parent.height
            color: Colors.glassBand
        }
        Label {
            id: typed
            x: Theme.radiusPiece + 16
            y: 8
            height: win.row
            text: (win.last?.keys ?? []).map(k => Names.keys(k, Tr.t)).join(", ")
            use: "key"
            weight: Font.Bold
            font.pixelSize: win.letters
            color: Colors.glassBright
        }
        // Three rows, more only when the display is not wide enough.
        Grid {
            id: list
            readonly property var next: win.last?.next ?? []
            readonly property int most: Math.max(1, Math.floor(width / Math.round(260 * Config.textScale)))
            x: typed.x + typed.width + 40
            y: 8
            width: parent.width - x - 16
            flow: Grid.TopToBottom
            rows: Math.max(1, Math.min(next.length, 3), Math.ceil(next.length / most))
            Repeater {
                model: list.next
                Item {
                    id: one
                    required property var modelData
                    readonly property bool more: modelData.command === null
                    width: Math.floor(list.width / list.most)
                    height: win.row
                    Label {
                        id: key
                        height: parent.height
                        width: Math.max(implicitWidth, Math.round(20 * Config.textScale))
                        text: Names.keys(one.modelData.key, Tr.t)
                        textFormat: Text.PlainText
                        use: "key"
                        weight: Font.Bold
                        font.pixelSize: win.letters
                        color: Colors.glassBright
                    }
                    Label {
                        x: key.width + 12
                        height: parent.height
                        width: Math.min(implicitWidth, parent.width - x - 20)
                        text: one.modelData.label || (one.more ? Tr.t("key.more") : Names.plain(one.modelData.command, Tr.t))
                        textFormat: Text.PlainText
                        maximumLineCount: 1
                        font.pixelSize: win.letters
                        color: one.more ? Colors.glassDim : Colors.glassInk
                    }
                }
            }
        }
    }
}
