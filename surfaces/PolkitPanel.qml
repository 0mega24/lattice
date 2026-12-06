import QtQuick
import QtQuick.Layouts
import qs.config
import qs.theme
import qs.components

// PolicyKit authentication. Floats in the middle of the screen; Escape cancels.
Panel {
    id: root
    readonly property var flow: ShellState.polkit?.flow ?? null
    title: "authentication"
    showClose: false
    implicitWidth: Theme.panelRegular
    keys: [["↵", "authenticate"], ["esc", "cancel"]]

    Label {
        Layout.fillWidth: true
        Layout.margins: 10
        text: root.flow?.message ?? ""
        wrapMode: Text.Wrap
    }
    Label {
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 10
        visible: text !== ""
        text: root.flow?.supplementaryMessage ?? ""
        color: root.flow?.supplementaryIsError ? Colors.red : Colors.dim
        wrapMode: Text.Wrap
        font.pixelSize: Theme.textSmall
    }
    Field {
        id: field
        Layout.fillWidth: true
        Layout.margins: 8
        prompt: "#"
        password: !(root.flow?.responseVisible ?? false)
        placeholder: root.flow?.inputPrompt ?? "password"
        enabled: root.flow?.isResponseRequired ?? false
        Component.onCompleted: focusInput()
        onAccepted: {
            root.flow?.submit(text);
            text = "";
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.margins: 8
        Item {
            Layout.fillWidth: true
        }
        Button {
            text: "cancel"
            onClicked: root.flow?.cancelAuthenticationRequest()
        }
        Button {
            text: "authenticate"
            kind: "primary"
            onClicked: field.accepted()
        }
    }
}
