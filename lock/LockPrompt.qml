pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Widgets

// The login beside the clock, one stack: a ring in which each letter lights an arc, or dashes that rise; who it is;
// and what to do. The field itself is invisible, and shows for prompts that echo, such as one-time codes.
Item {
    id: root
    required property var context
    property bool preview: false
    property bool greeter: false
    // What the password does instead of unlocking: [name, icon, word], or null.
    property var act: null
    readonly property bool ringed: LockTheme.settings.lockPrompt !== "dashes"
    property real ringTall: 150
    property color ink: LockTheme.foreground
    property bool shaded: false
    readonly property real words: Math.round(Math.max(18, Math.min(36, ringTall * 0.15)))
    implicitWidth: Math.round(Math.max(180, ringTall * 1.3))
    implicitHeight: stack.height
    readonly property int typed: password.text.length
    readonly property bool busy: context.checking ?? (context.busy && !context.responseRequired)
    readonly property bool failed: (context.trouble ?? "") !== ""
    readonly property bool echo: context.responseVisible
    property bool caps: false
    property bool ctrl: false
    // Gets each key first; true when it took the key.
    property var keys: () => false

    signal dropped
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
            if (drawn.item?.fail)
                drawn.item.fail();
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
    Translate {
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

    Column {
        id: stack
        anchors.centerIn: parent
        width: parent.width
        Loader {
            id: drawn
            anchors.horizontalCenter: parent.horizontalCenter
            transform: shift
            sourceComponent: root.ringed ? ring : dashes
        }
        Item {
            width: 1
            height: 16
        }
        LockWords {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.act ? root.act[2] : Quickshell.env("USER") || ""
            font.pixelSize: root.words
            strong: true
            color: root.ink
            shaded: root.shaded
        }
        Item {
            width: 1
            height: 4
        }
        LockWords {
            id: hint
            font.pixelSize: Math.max(15, Math.round(root.words * 0.72))
            anchors.horizontalCenter: parent.horizontalCenter
            // A sentence is wider than the ring: it hangs over on both sides, and takes a second line after that.
            width: Math.min(sentence.advanceWidth + 2, parent.width * 1.8)
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            TextMetrics {
                id: sentence
                font: hint.font
                text: hint.text
            }
            readonly property bool bad: root.failed && root.typed === 0 && !root.busy
            text: {
                if (root.busy)
                    return Tr.t("lock.checking");
                if (root.caps && root.typed > 0)
                    return Tr.t("lock.caps");
                if (root.typed > 0)
                    return Tr.t("lock.enter." + (root.act ? root.act[0] : root.greeter ? "login" : "unlock"));
                if (root.failed)
                    return root.context.status;
                if (root.act)
                    return Tr.t("lock.ask." + root.act[0]);
                return root.echo ? root.context.status : root.preview ? Tr.t("lock.preview") : Tr.t("lock.type");
            }
            color: bad ? LockTheme.red : root.ink
            shaded: root.shaded
        }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            height: root.echo ? 38 : 0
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
                    if (text.length !== previousLength && text.length > 0 && drawn.item?.hit)
                        drawn.item.hit(text.length > previousLength ? "key" : "back");
                    previousLength = text.length;
                }
                Component.onCompleted: forceActiveFocus()
                onEnabledChanged: if (enabled)
                    forceActiveFocus()
                onAccepted: root.submit()
                // Qt does not tell the state of Caps Lock: a letter without the case of Shift does.
                Keys.onReleased: event => root.ctrl = event.key !== Qt.Key_Control && event.modifiers & Qt.ControlModifier
                Keys.onPressed: event => {
                    root.ctrl = event.key === Qt.Key_Control || event.modifiers & Qt.ControlModifier;
                    if (root.keys(event)) {
                        event.accepted = true;
                        return;
                    }
                    const t = event.text;
                    if (event.key === Qt.Key_CapsLock)
                        root.caps = false;
                    else if (t.length === 1 && t.toLowerCase() !== t.toUpperCase())
                        root.caps = (t !== t.toLowerCase()) !== !!(event.modifiers & Qt.ShiftModifier);
                    event.accepted = false;
                }
                Keys.onEscapePressed: {
                    clear();
                    root.dropped();
                    root.context.cancel();
                }
            }
        }
    }
    Component {
        id: ring
        LockRing {
            width: root.ringTall
            height: root.ringTall
            thickness: Math.max(6, Math.round(width / 26))
            hasInput: root.typed > 0
            busy: root.busy
            // Your picture, or your letter; a chosen act has its sign there.
            ClippingRectangle {
                anchors.centerIn: parent
                width: Math.round(parent.width * 0.74)
                height: width
                radius: width / 2 // round: avatar
                color: LockTheme.surface
                LockWords {
                    anchors.centerIn: parent
                    visible: face.status !== Image.Ready && root.act === null
                    text: (Quickshell.env("USER") || "?").charAt(0).toUpperCase()
                    color: root.failed && root.typed === 0 ? LockTheme.red : LockTheme.accent
                    font.pixelSize: parent.width * 0.42
                    strong: true
                }
                Image {
                    id: face
                    anchors.fill: parent
                    visible: root.act === null
                    source: "file://" + LockTheme.home + "/.face"
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 256
                    sourceSize.height: 256
                }
                LockIcon {
                    anchors.centerIn: parent
                    visible: root.act !== null
                    name: root.act?.[1] ?? "power"
                    size: parent.width * 0.4
                    color: LockTheme.accent
                }
            }
        }
    }
    Component {
        id: dashes
        Row {
            id: dashRow
            height: 44
            spacing: 5
            // The wave while the password is checked.
            property real sweep: 0
            NumberAnimation on sweep {
                running: root.busy && LockTheme.slow > 0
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
                    width: 13
                    height: 44
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: root.busy && LockTheme.slow > 0 ? 6 + 22 * Math.max(0, Math.cos((dashRow.sweep - dash.index / 12) * 2 * Math.PI)) : dash.on ? 28 : 6
                        radius: 3
                        color: dash.on ? LockTheme.accent : LockTheme.alpha(LockTheme.foreground, 0.45)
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
    }
}
