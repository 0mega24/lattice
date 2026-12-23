pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets

// The password: dashes that rise with each letter, or your picture in a ring. The field itself is
// invisible, and shows for prompts that echo, such as one-time codes.
Column {
    id: root
    required property var context
    property bool preview: false
    property bool greeter: false
    property color ink: LockTheme.foreground
    readonly property bool ringed: LockTheme.settings.lockPrompt === "ring"
    readonly property bool busy: context.checking ?? (context.busy && !context.responseRequired)
    readonly property bool failed: context.status.startsWith("Authentication failed") || context.status.startsWith("Authentication error")
    readonly property bool echo: context.responseVisible
    property bool caps: false
    width: 320
    spacing: 12

    function take() {
        password.forceActiveFocus();
    }
    function submit() {
        if (password.text.length === 0 && !root.preview)
            return;
        const response = password.text;
        password.clear();
        context.submit(response);
    }
    Connections {
        target: root.context
        ignoreUnknownSignals: true
        function onFailed() {
            shake.restart();
            if (ring.item)
                ring.item.fail();
        }
        function onResponseRequiredChanged() {
            if (root.context.responseRequired)
                root.take();
        }
        function onBusyChanged() {
            if (!root.context.busy)
                root.take();
        }
    }
    transform: Translate {
        id: shift
    }
    SequentialAnimation {
        id: shake
        Step {
            to: -12
        }
        Step {
            to: 10
        }
        Step {
            to: -6
        }
        Step {
            to: 0
        }
    }
    component Step: NumberAnimation {
        target: shift
        property: "x"
        duration: LockTheme.fast / 2.5
    }

    Loader {
        id: ring
        anchors.horizontalCenter: parent.horizontalCenter
        active: root.ringed
        visible: active
        sourceComponent: LockRing {
            hasInput: password.text.length > 0
            busy: root.busy
            ClippingRectangle {
                anchors.centerIn: parent
                width: 112
                height: 112
                radius: 56 // round: avatar
                color: LockTheme.surface
                Text {
                    anchors.centerIn: parent
                    visible: face.status !== Image.Ready
                    text: (Quickshell.env("USER") || "?").charAt(0).toUpperCase()
                    color: LockTheme.accent
                    font.family: LockTheme.faces.title.family
                    font.weight: LockTheme.faces.title.weight
                    font.variableAxes: LockTheme.faces.title.axes
                    font.pixelSize: 44
                }
                Image {
                    id: face
                    anchors.fill: parent
                    source: "file://" + LockTheme.home + "/.face"
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 224
                    sourceSize.height: 224
                }
            }
        }
    }
    Row {
        id: dashes
        anchors.horizontalCenter: parent.horizontalCenter
        visible: !root.ringed && !root.echo
        height: 44
        spacing: 5
        // The wave while the password is checked.
        property real sweep: 0
        NumberAnimation on sweep {
            running: root.busy && dashes.visible && LockTheme.slow > 0
            from: 0
            to: 1
            duration: LockTheme.slow * 3
            loops: Animation.Infinite
        }
        Repeater {
            model: 12
            Item {
                id: dash
                required property int index
                readonly property bool on: root.busy || index < password.text.length
                width: 20
                height: 44
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: root.busy && LockTheme.slow > 0 ? 6 + 22 * Math.max(0, Math.cos((dashes.sweep - dash.index / 12) * 2 * Math.PI)) : dash.on ? 28 : 6
                    radius: 3
                    color: dash.on ? LockTheme.accent : LockTheme.alpha(root.ink, 0.45)
                    Behavior on height {
                        enabled: !root.busy
                        NumberAnimation {
                            duration: LockTheme.fast
                            easing.type: Easing.OutBack
                        }
                    }
                }
            }
        }
    }
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 300
        height: root.echo ? 48 : 0
        Rectangle {
            anchors.fill: parent
            visible: root.echo
            radius: 6
            color: LockTheme.alpha(LockTheme.surface, 0.72)
            border.width: password.activeFocus ? 2 : 0
            border.color: LockTheme.accent
        }
        Controls.TextField {
            id: password
            anchors.fill: parent
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            opacity: root.echo ? 1 : 0
            color: LockTheme.foreground
            font.family: LockTheme.faces.typed.family
            font.weight: LockTheme.faces.typed.weight
            font.variableAxes: LockTheme.faces.typed.axes
            font.pixelSize: 15
            background: null
            padding: 0
            verticalAlignment: TextInput.AlignVCenter
            echoMode: root.echo ? TextInput.Normal : TextInput.Password
            enabled: !root.context.busy || root.context.responseRequired
            focus: true
            property int previousLength: 0
            onTextChanged: {
                if (ring.item && text.length !== previousLength && text.length > 0)
                    ring.item.hit(text.length > previousLength ? "key" : "back");
                previousLength = text.length;
            }
            Component.onCompleted: forceActiveFocus()
            onEnabledChanged: if (enabled)
                forceActiveFocus()
            onAccepted: root.submit()
            // Qt does not tell the state of Caps Lock: a letter without the case of Shift does.
            Keys.onPressed: event => {
                const t = event.text;
                if (event.key === Qt.Key_CapsLock)
                    root.caps = false;
                else if (t.length === 1 && t.toLowerCase() !== t.toUpperCase())
                    root.caps = (t !== t.toLowerCase()) !== !!(event.modifiers & Qt.ShiftModifier);
                event.accepted = false;
            }
            Keys.onEscapePressed: {
                clear();
                root.context.cancel();
            }
        }
    }
    Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        readonly property bool bad: root.failed && password.text.length === 0
        text: {
            if (root.busy)
                return "Checking";
            if (root.caps && password.text.length > 0)
                return "Caps Lock is on";
            if (password.text.length > 0)
                return root.greeter ? "Enter to log in" : "Enter to unlock";
            if (root.failed)
                return root.context.status.startsWith("Authentication failed") ? "Wrong password, try again" : root.context.status;
            return root.echo ? root.context.status : root.preview ? "Preview, not locked" : "Type your password";
        }
        color: bad ? LockTheme.red : root.ink
        font.family: LockTheme.faces.words.family
        font.weight: LockTheme.faces.words.weight
        font.variableAxes: LockTheme.faces.words.axes
        font.pixelSize: 14
    }
}
