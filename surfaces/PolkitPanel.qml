import QtQuick
import Quickshell
import qs.config
import qs.theme
import qs.components

// A program asks for the password (PolicyKit): the screen steps back, and in the middle is the ring of the lock with what is asked
// and one line that says what to do. Escape cancels; a click beside it does nothing, so no question is lost by accident.
Item {
    id: root
    // How far it is in, 0 to 1.
    property real shown: 1
    readonly property var flow: ShellState.polkit?.flow ?? null
    readonly property int letters: Math.round(Config.launcherText * Config.textScale)
    readonly property color ink: "#ececee"
    readonly property bool asks: flow?.isResponseRequired ?? false
    property bool wrong: false
    property bool sent: false
    // On the way out the words stay.
    property string message: ""
    property string action: ""
    function read() {
        if (!flow)
            return;
        // "Authentication is needed to do this" is "Do this".
        const what = flow.message.replace(/^Authentication is (?:required|needed) (?:to|for) /i, "").replace(/\.$/, "");
        message = what ? what[0].toUpperCase() + what.slice(1) : Tr.t("ask.title");
        action = flow.actionId;
    }
    onFlowChanged: {
        wrong = sent = false;
        field.text = "";
        read();
    }
    readonly property string who: {
        const one = flow?.selectedIdentity, name = one?.string ?? "";
        return name && name !== Quickshell.env("USER") ? name : "";
    }
    readonly property string prompt: (flow?.inputPrompt ?? "").replace(/[:\s]+$/, "")
    Connections {
        target: root.flow
        function onMessageChanged() {
            root.read();
        }
        function onAuthenticationFailed() {
            root.wrong = true;
            root.sent = false;
            ring.fail();
        }
        function onIsResponseRequiredChanged() {
            if (root.asks) {
                root.sent = false;
                field.forceActiveFocus();
            }
        }
    }
    // After the window gave the keys to this part.
    Component.onCompleted: {
        read();
        Qt.callLater(() => field.forceActiveFocus());
    }
    function submit() {
        if (!asks || !field.text)
            return;
        wrong = false;
        sent = true;
        flow.submit(field.text);
        field.text = "";
    }

    Rectangle {
        anchors.fill: parent
        // Dark in light mode too, as the lock is.
        color: Colors.alpha(Colors.shade(0.16, 0.06), 0.45)
        opacity: root.shown
    }
    // It has the keys as long as it is there.
    MouseArea {
        anchors.fill: parent
        onClicked: field.forceActiveFocus()
    }
    TextInput {
        id: field
        // Not seen: the ring lights instead. Only what is no secret is shown, below.
        opacity: 0
        width: 1
        enabled: root.asks
        echoMode: root.flow?.responseVisible ? TextInput.Normal : TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
        property int had: 0
        onEnabledChanged: if (enabled)
            forceActiveFocus()
        onTextEdited: root.wrong = false
        onTextChanged: {
            if (text.length !== had && !root.sent)
                ring.hit(text.length < had);
            had = text.length;
        }
        onAccepted: root.submit()
        // An empty field must not go back (close) on Backspace.
        Keys.onPressed: event => event.accepted = event.key === Qt.Key_Backspace && !text
    }
    Item {
        id: middle
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.45 - ring.height / 2 + 24 * (1 - root.shown))
        opacity: Math.max(0, root.shown * 2 - 1)
        width: Math.min(root.width - 80, Math.round(760 * Config.textScale))
        Ring {
            id: ring
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(142 * Config.lockRingSize * Config.textScale)
            height: width
            thickness: width * 0.042
            ground: Colors.alpha(Colors.shade(0.16, 0.12), 0.9)
            typed: field.text !== ""
            busy: root.sent
            scale: 0.86 + 0.14 * root.shown
            Icon {
                anchors.centerIn: parent
                name: "shield"
                size: Math.round(parent.width * 0.31)
                color: root.wrong ? Colors.redOnDark : Colors.accent
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: field.text ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    field.forceActiveFocus();
                    root.submit();
                }
            }
        }
        Column {
            id: words
            anchors.top: ring.bottom
            anchors.topMargin: 14
            width: parent.width
            spacing: 4
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 3
                text: root.message
                textFormat: Text.PlainText
                weight: Font.Bold
                font.pixelSize: Math.round(root.letters * 1.6)
                color: root.ink
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                textFormat: Text.PlainText
                text: root.sent ? Tr.t("ask.checking") : root.wrong ? Tr.t("ask.wrong") : root.flow?.responseVisible && field.text ? field.text : field.text ? Tr.t("ask.enter") : root.flow?.supplementaryMessage || (/^password$/i.test(root.prompt) || !root.prompt ? root.who ? Tr.t("ask.passwordOf", {
                        name: root.who
                    }) : Tr.t("ask.password") : root.prompt)
                font.pixelSize: root.letters
                color: root.wrong || root.flow?.supplementaryIsError && !field.text ? Colors.redOnDark : root.ink
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: text !== ""
                text: root.action
                textFormat: Text.PlainText
                font.pixelSize: root.letters
                color: Colors.alpha(root.ink, 0.6)
            }
        }
    }
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - Config.launcherGap - height
        width: way.width + 32
        height: 36
        opacity: Math.max(0, root.shown * 2 - 1)
        Row {
            id: way
            anchors.centerIn: parent
            spacing: 7
            Label {
                use: "key"
                text: "esc"
                font.pixelSize: root.letters
                color: Colors.light ? root.ink : Colors.glassBright
            }
            Label {
                text: Tr.t("key.cancel")
                font.pixelSize: root.letters
                color: Colors.alpha(root.ink, back.containsMouse ? 1 : 0.8)
            }
        }
        MouseArea {
            id: back
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.flow?.cancelAuthenticationRequest()
        }
    }
}
