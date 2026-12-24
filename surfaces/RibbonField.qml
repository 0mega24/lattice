import QtQuick
import qs.config
import qs.theme
import qs.components

// A row of the ribbon to type in.
Rectangle {
    id: root
    property var panel
    property alias text: input.text
    property alias input: input
    property bool password: false
    property string placeholder: ""
    // function(event) -> bool. Alt chords go here first: TextInput would type Alt+1 as "1".
    property var altKeys: null
    signal accepted
    function focusInput() {
        input.forceActiveFocus();
    }
    width: parent?.width ?? 0
    height: panel?.rowTall ?? 42
    radius: Theme.radiusBar
    color: Colors.alpha(Colors.glassInk, input.activeFocus ? 0.14 : 0.07)
    opacity: enabled ? 1 : 0.55
    TextInput {
        id: input
        x: 14
        width: parent.width - 28
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        clip: true
        color: Colors.glassInk
        font.family: Theme.faces.typed.family
        font.weight: Theme.faces.typed.weight
        font.variableAxes: Theme.faces.typed.axes
        font.pixelSize: root.panel?.letters ?? 15
        selectionColor: Colors.accent
        selectedTextColor: Colors.onAccent
        echoMode: root.password ? TextInput.Password : TextInput.Normal
        cursorDelegate: Rectangle {
            width: 2
            color: Colors.glassBright
            visible: input.cursorVisible
        }
        // A row that the arrows chose has the enter key.
        onAccepted: if (!root.panel?.chosen)
            root.accepted()
        onTextEdited: root.panel?.choose(null)
        Keys.onPressed: event => {
            if (event.modifiers & Qt.AltModifier && root.altKeys)
                event.accepted = root.altKeys(event);
        }
    }
    Label {
        x: 14
        width: parent.width - 28
        height: parent.height
        visible: !input.text && !input.preeditText
        text: root.placeholder
        use: "typed"
        font.pixelSize: input.font.pixelSize
        color: Colors.glassFaint
    }
}
