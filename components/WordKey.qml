import QtQuick
import qs.config
import qs.theme

// A key and what it does, as plain words on a picture: the key bright, the rest dim.
Text {
    id: root
    property string key
    property string words
    property var run: null
    readonly property bool shown: Config.keyLabels !== "alt" || ShellState.altHeld
    textFormat: Text.StyledText
    text: (shown ? `<font color="#ffffff"><b>${key}</b></font>&nbsp;&nbsp;` : "") + words.replace(/&/g, "&amp;").replace(/</g, "&lt;")
    color: Qt.rgba(1, 1, 1, mouse.containsMouse && run ? 1 : 0.72)
    font.family: Theme.faces.words.family
    font.weight: Theme.faces.words.weight
    font.variableAxes: Theme.faces.words.axes
    font.pixelSize: Theme.textBody
    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.margins: -5
        enabled: root.run !== null
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.run()
    }
}
