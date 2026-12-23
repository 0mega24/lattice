pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components
import "../services/keynames.js" as Names

// The keys that can follow while a chord of Shale waits for one, at the bottom of the focused screen. It takes
// no input: Shale has the keyboard. A chord that is typed at once shows nothing.
PanelWindow {
    id: win
    readonly property var chord: Shale.session.chord
    // Stays while the panel fades.
    property var last: null
    property bool open: false
    onChordChanged: {
        if (!chord) {
            open = false;
            return;
        }
        last = chord;
        if (!open)
            pause.restart();
    }
    Timer {
        id: pause
        interval: 200
        onTriggered: {
            if (!win.chord)
                return;
            win.screen = ShellState.focusedScreen ?? Quickshell.screens[0];
            win.open = true;
        }
    }

    visible: face.opacity > 0
    anchors.bottom: true
    margins.bottom: 48
    // Clear of the dock, and it takes no place from the windows itself.
    exclusionMode: ExclusionMode.Normal
    implicitWidth: content.implicitWidth + 2 * Theme.gap + 8
    implicitHeight: content.implicitHeight + 2 * Theme.gap + 8
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-whichkey"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        id: face
        anchors.fill: parent
        radius: Theme.radiusPanel
        color: Colors.panel
        opacity: win.open ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.fast2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.standard
            }
        }
        ColumnLayout {
            id: content
            anchors.centerIn: parent
            spacing: Theme.gap
            Label {
                text: (win.last?.keys ?? []).map(Names.keys).join(", ")
                use: "key"
                font.pixelSize: Theme.textSmall
                color: Colors.accent
            }
            GridLayout {
                flow: GridLayout.TopToBottom
                rows: Math.max(4, Math.ceil((win.last?.next.length ?? 0) / 3))
                columnSpacing: 24
                rowSpacing: 6
                Repeater {
                    model: win.last?.next ?? []
                    RowLayout {
                        id: row
                        required property var modelData
                        spacing: 10
                        Label {
                            Layout.minimumWidth: 24
                            text: Names.keys(row.modelData.key)
                            use: "key"
                            font.pixelSize: Theme.textSmall
                            color: Colors.ink
                        }
                        Label {
                            Layout.maximumWidth: 260
                            text: row.modelData.command === null ? "more keys" : Names.plain(row.modelData.command)
                            textFormat: Text.PlainText
                            font.pixelSize: Theme.textSmall
                            color: row.modelData.command === null ? Colors.accent : Colors.dim
                        }
                    }
                }
            }
        }
    }
}
