import QtQuick
import qs.config
import qs.theme
import qs.components

// One row of the settings (SettingsPages.qml says what is in it): its name, and what it is set to at the end.
Item {
    id: root
    property var row: null
    // The title of a group instead.
    property string head: ""
    property var tone: undefined
    property bool chosen: false
    property int letters: 15
    // There is room for a word about each.
    property bool helps: false
    readonly property string kind: row?.kind ?? "none"
    readonly property bool can: row?.can() ?? false
    readonly property bool live: row?.live?.() ?? false
    readonly property bool changed: row?.changed?.() ?? false
    readonly property bool under: hand.containsMouse || back.containsMouse || groove.held
    signal used
    signal entered
    signal undone
    readonly property alias edited: input.activeFocus
    signal dragged(real x, real y)
    signal dropped(real x, real y)
    // The keys come back from the text.
    signal done

    function edit() {
        input.forceActiveFocus();
        input.selectAll();
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusBar
        visible: root.row !== null && root.kind !== "none"
        color: root.live ? Colors.glassChosen : Colors.alpha(Colors.accent, root.chosen ? 0.26 : root.under && root.can ? 0.14 : 0)
        Behavior on color {
            ColorAnimation {
                duration: Motion.fast2
            }
        }
    }
    MouseArea {
        id: hand
        property point from
        property bool far: false
        anchors.fill: parent
        enabled: root.row !== null && root.kind !== "none"
        hoverEnabled: true
        preventStealing: true
        cursorShape: far ? Qt.ClosedHandCursor : root.can ? Qt.PointingHandCursor : Qt.ArrowCursor
        onEntered: root.entered()
        onPressed: m => {
            from = Qt.point(m.x, m.y);
            far = false;
        }
        onPositionChanged: m => {
            if (pressed && root.can && root.row?.onto && (far || Math.abs(m.x - from.x) + Math.abs(m.y - from.y) > 10)) {
                far = true;
                root.dragged(m.x, m.y);
            }
        }
        onReleased: m => {
            if (far)
                root.dropped(m.x, m.y);
        }
        onClicked: {
            if (!far)
                root.used();
        }
    }
    Label {
        id: name
        x: 12
        height: parent.height
        width: Math.min(implicitWidth, ends.x - x - 8)
        text: root.head || (root.row?.name() ?? "")
        textFormat: Text.PlainText
        maximumLineCount: 1
        weight: root.head || root.live ? Font.Bold : Font.Normal
        font.pixelSize: root.letters
        color: root.tone ?? (root.head || root.can ? Colors.glassInk : Colors.glassFaint)
        opacity: root.head || root.can || root.kind === "none" ? 1 : 0.6
    }
    Label {
        x: name.x + name.width + 24
        height: parent.height
        width: Math.max(0, ends.x - x - 24)
        visible: root.helps && !root.head && width > 60
        text: root.row?.help ?? ""
        textFormat: Text.PlainText
        maximumLineCount: 1
        font.pixelSize: root.letters
        color: Colors.glassFaint
    }
    Label {
        use: "key"
        x: ends.x - width - 8
        height: parent.height
        visible: ShellState.altHeld && text !== ""
        text: root.row?.key ?? ""
        font.pixelSize: root.letters
        color: Colors.glassBright
    }
    // Back to the usual value.
    Icon {
        x: ends.x - 24
        anchors.verticalCenter: parent.verticalCenter
        visible: root.changed && !ShellState.altHeld && (root.under || root.chosen)
        name: "rotate"
        size: 14
        color: back.containsMouse ? Colors.glassInk : Colors.glassBright
        MouseArea {
            id: back
            anchors.fill: parent
            anchors.margins: -8
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.entered()
            onClicked: root.undone()
        }
    }

    Row {
        id: ends
        x: parent.width - width - 12
        height: parent.height
        spacing: 12
        opacity: root.can || root.kind === "tones" ? 1 : 0.6
        Flip {
            visible: root.kind === "switch"
            anchors.verticalCenter: parent.verticalCenter
            enabled: root.can
            opacity: 1
            on: root.row?.on?.() ?? false
            onFlipped: root.used()
        }
        Item {
            id: groove
            readonly property alias held: slide.pressed
            readonly property real part: Math.max(0, Math.min(1, root.row?.part?.() ?? 0))
            visible: root.kind === "number"
            // It comes under the hand: at rest a number looks as every other value.
            opacity: root.under || root.chosen ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Motion.fast2
                }
            }
            width: Math.round(88 * Config.textScale)
            height: parent.height
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 3
                radius: 1
                color: Colors.alpha(Colors.glassInk, 0.22)
                Rectangle {
                    width: parent.width * groove.part
                    height: parent.height
                    radius: 1
                    color: Colors.accent
                }
            }
            MouseArea {
                id: slide
                anchors.fill: parent
                anchors.leftMargin: -8
                anchors.rightMargin: -6
                enabled: root.can
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.SizeHorCursor
                onEntered: root.entered()
                onPressed: m => root.row.put(Math.max(0, Math.min(1, (m.x - 8) / groove.width)))
                onPositionChanged: m => {
                    if (pressed)
                        root.row.put(Math.max(0, Math.min(1, (m.x - 8) / groove.width)));
                }
            }
        }
        Label {
            id: figure
            visible: root.kind === "number" || root.kind === "word" || root.kind === "key"
            height: parent.height
            width: root.kind === "number" ? Math.max(Math.round(50 * Config.textScale), implicitWidth) : Math.min(implicitWidth, root.width * 0.62)
            horizontalAlignment: Text.AlignRight
            use: root.kind === "key" ? "key" : "words"
            text: root.kind === "text" ? "" : root.row?.shows?.() ?? ""
            textFormat: Text.PlainText
            maximumLineCount: 1
            font.pixelSize: root.letters
            color: root.row?.twice ? Colors.yellow : Colors.glassBright
        }
        Item {
            visible: root.kind === "text"
            width: Math.round(190 * Config.textScale)
            height: parent.height
            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                anchors.leftMargin: -8
                anchors.rightMargin: -8
                radius: Theme.radiusBar - 2
                color: Colors.alpha(Colors.glassInk, input.activeFocus ? 0.16 : 0)
            }
            TextInput {
                id: input
                readonly property string kept: root.kind === "text" ? root.row?.shows() ?? "" : ""
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                opacity: activeFocus ? 1 : 0
                clip: true
                enabled: root.can && root.kind === "text"
                color: Colors.glassInk
                font.family: Theme.faces.typed.family
                font.weight: Theme.faces.typed.weight
                font.variableAxes: Theme.faces.typed.axes
                font.pixelSize: root.letters
                selectionColor: Colors.accent
                selectedTextColor: Colors.onAccent
                onKeptChanged: text = kept
                // Only enter keeps what was typed.
                onActiveFocusChanged: if (!activeFocus)
                    text = kept
                Component.onCompleted: text = kept
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape)
                        root.done();
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.row.save(text);
                        root.done();
                    } else if (event.key !== Qt.Key_Up && event.key !== Qt.Key_Down && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) {
                        // The rest is for the text, or for nobody.
                        event.accepted = event.key === Qt.Key_Backspace && !text;
                        return;
                    }
                    event.accepted = true;
                }
            }
            Label {
                anchors.fill: parent
                horizontalAlignment: Text.AlignRight
                visible: !input.activeFocus
                text: input.kept.replace(Config.home, "~") || root.row?.holder || Tr.t("state.notSet")
                textFormat: Text.PlainText
                maximumLineCount: 1
                elide: Text.ElideMiddle
                font.pixelSize: root.letters
                color: input.kept ? Colors.glassBright : Colors.glassFaint
            }
            // Over the text until it is edited: hover and press are those of the row.
            MouseArea {
                anchors.fill: parent
                enabled: !input.activeFocus
                hoverEnabled: true
                cursorShape: Qt.IBeamCursor
                onEntered: root.entered()
                onClicked: root.used()
            }
        }
        Rectangle {
            visible: !!root.row?.tone
            anchors.verticalCenter: parent.verticalCenter
            width: 14
            height: 14
            radius: 4
            color: root.kind === "text" ? root.row?.tone?.() ?? "transparent" : "transparent"
        }
        Repeater {
            model: root.kind === "tones" ? root.row.tones() : []
            Rectangle {
                required property color modelData
                y: (ends.height - height) / 2
                width: 16
                height: 16
                radius: 4
                color: modelData
            }
        }
    }
}
