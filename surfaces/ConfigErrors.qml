pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// What is wrong in the config of Shale, after a load with errors: a card in the corner as the one of a capture, until a load without one
// or a click. The next load with errors, or one more error, shows it again.
PanelWindow {
    id: win
    readonly property var config: Shale.session.config
    readonly property string version: config.loads + " " + config.error_count
    property string hidden: ""
    readonly property bool open: config.error_count > 0 && version !== hidden && ShellState.panel === ""
    readonly property int most: 4
    readonly property int margin: 16
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    // Stay while the card fades.
    property var errors: []
    property int count: 0
    onOpenChanged: if (open)
        screen = ShellState.focusedScreen ?? Quickshell.screens[0]
    onConfigChanged: if (config.error_count > 0) {
        errors = config.errors.slice(0, most);
        count = config.error_count;
    }

    visible: face.opacity > 0
    anchors {
        top: true
        right: true
    }
    margins {
        top: Config.pieceGap
        right: Config.launcherGap
    }
    implicitWidth: Math.round(480 * Config.textScale)
    implicitHeight: words.height + 28
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-config-errors"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        id: face
        anchors.fill: parent
        opacity: win.open ? 1 : 0
        scale: 0.9 + 0.1 * opacity
        transformOrigin: Item.TopRight
        Behavior on opacity {
            id: way
            Reveal {
                open: way.targetValue > 0
            }
        }
        Piece {
            anchors.fill: parent
            color: Colors.glassBand
        }
        Column {
            id: words
            x: win.margin
            y: 14
            width: parent.width - 2 * win.margin
            spacing: 8
            Label {
                width: parent.width - 28
                text: Tr.t("errors.shale", {
                    n: win.count
                })
                weight: Font.Bold
                font.pixelSize: win.letters
                color: Colors.red
            }
            Repeater {
                model: win.errors
                Label {
                    required property string modelData
                    width: words.width
                    text: modelData
                    textFormat: Text.PlainText
                    use: "code"
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    font.pixelSize: win.letters
                    color: Colors.glassInk
                }
            }
            Label {
                visible: win.count > win.errors.length
                text: Tr.t("errors.more", {
                    n: win.count - win.errors.length
                })
                font.pixelSize: win.letters
                color: Colors.glassDim
            }
        }
        Icon {
            x: parent.width - width - win.margin
            y: 16
            name: "x"
            size: 16
            color: hand.containsMouse ? Colors.glassInk : Colors.glassDim
        }
        MouseArea {
            id: hand
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: win.hidden = win.version
        }
    }
}
