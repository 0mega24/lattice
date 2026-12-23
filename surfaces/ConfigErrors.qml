pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// What is wrong in the config of Shale, after a load with errors: a card in the corner until a load without
// one, or a click. The next load with errors shows it again.
PanelWindow {
    id: win
    readonly property var config: Shale.session.config
    property int hidden: 0
    readonly property bool open: config.error_count > 0 && config.loads !== hidden
    readonly property int most: 4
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
        top: Theme.barInset
        right: 16
    }
    implicitWidth: Math.round(460 * Config.panelScale)
    implicitHeight: content.implicitHeight + 28
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-config-errors"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        id: face
        anchors.fill: parent
        radius: Theme.radiusPanel
        color: Colors.panel
        opacity: win.open ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.moderate2
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.standard
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: win.hidden = win.config.loads
        }
        ColumnLayout {
            id: content
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 14
            }
            spacing: Theme.gap
            RowLayout {
                Label {
                    Layout.fillWidth: true
                    text: win.count === 1 ? "An error in the config of Shale" : win.count + " errors in the config of Shale"
                    weight: Font.DemiBold
                    color: Colors.red
                }
                Label {
                    text: "click to hide"
                    font.pixelSize: Theme.textHint
                    color: Colors.faint
                }
            }
            Repeater {
                model: win.errors
                Label {
                    required property string modelData
                    Layout.fillWidth: true
                    text: modelData
                    textFormat: Text.PlainText
                    use: "code"
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    font.pixelSize: Theme.textSmall
                }
            }
            Label {
                visible: win.count > win.errors.length
                text: "and " + (win.count - win.errors.length) + " more"
                font.pixelSize: Theme.textSmall
                color: Colors.dim
            }
        }
    }
}
