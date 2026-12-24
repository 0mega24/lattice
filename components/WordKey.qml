import QtQuick
import qs.config
import qs.theme

// A key and what it does, as plain words on glass: the key bright, the rest dim.
Text {
    id: root
    property string key
    property string words
    property var run: null
    // Off while the keyboard is elsewhere: the key would do nothing.
    property bool live: true
    readonly property bool shown: Config.keyLabels !== "alt" || ShellState.altHeld
    textFormat: Text.StyledText
    text: (shown && key ? `<font color="${live ? Colors.glassBright : Colors.glassDim}"><b>${key}</b></font>&nbsp;&nbsp;` : "") + words.replace(/&/g, "&amp;").replace(/</g, "&lt;")
    color: mouse.containsMouse && run ? Colors.glassInk : Colors.glassDim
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
