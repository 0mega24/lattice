import QtQuick
import Quickshell
import Quickshell.Wayland

// The seconds left before a capture that waits; a click calls it off. Gone before the picture is
// taken, so it is never in it.
PanelWindow {
    id: root
    property string hint
    property int left: 0
    property var theme: null
    signal cancelled
    visible: left > 0
    anchors.top: true
    margins.top: 60
    implicitWidth: words.implicitWidth + 36
    implicitHeight: 48
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell-screenshot"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    Rectangle {
        anchors.fill: parent
        radius: 14
        color: root.theme?.barBackground ?? "black"
        Text {
            id: words
            anchors.centerIn: parent
            text: root.left + "   " + root.hint
            color: root.theme?.barText ?? "white"
            font.family: root.theme?.faces.words?.family ?? "sans"
            font.weight: root.theme?.faces.words?.weight ?? Font.Normal
            font.variableAxes: root.theme?.faces.words?.axes ?? ({})
            font.pixelSize: 15
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.cancelled()
        }
    }
}
