pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import QtQuick.Controls as Controls

Item {
    id: root
    component LockText: Text {
        color: LockTheme.foreground
        font.family: LockTheme.font
        font.pixelSize: 14
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
    }
    required property var context
    property bool preview: false
    // The login screen (greeter.qml): other words, and `prompt: false` leaves only the wallpaper.
    property bool greeter: false
    property bool prompt: true
    onPromptChanged: if (prompt)
        password.forceActiveFocus()
    property url snapshot: ""
    readonly property bool busy: context.busy && !context.responseRequired
    readonly property bool failed: context.status.startsWith("Authentication failed") || context.status.startsWith("Authentication error")
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property var battery: UPower.displayDevice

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
            ring.fail();
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    Rectangle {
        anchors.fill: parent
        color: LockTheme.background
    }
    Item {
        id: backdrop
        anchors.fill: parent
        scale: 1.08
        Component.onCompleted: scale = 1
        Behavior on scale {
            NumberAnimation {
                duration: 1400
                easing.type: Easing.OutCubic
            }
        }
        Image {
            id: wallpaper
            anchors.fill: parent
            visible: desktop.status !== Image.Ready
            source: LockTheme.wallpaper ? "file://" + LockTheme.wallpaper : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            layer.enabled: visible
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1
                blurMax: 48
            }
        }
        // Snapshots arrive raw from scripts/lock-session and are blurred here, on the GPU (on the CPU
        // it held up the lock and spun the fans). Drawn at a quarter size and scaled up, so that the
        // blur is wide enough to hide text.
        Image {
            id: desktop
            width: parent.width / 4
            height: parent.height / 4
            scale: 4
            transformOrigin: Item.TopLeft
            source: root.snapshot
            fillMode: Image.PreserveAspectCrop
            // Loaded before the first frame (about 0.1 s for 4K), so the wallpaper does not flash first.
            asynchronous: false
            cache: false
            mipmap: true
            layer.enabled: status === Image.Ready
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1
                blurMax: 48
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(LockTheme.background.r, LockTheme.background.g, LockTheme.background.b, 0.35)
            }
            GradientStop {
                position: 0.55
                color: Qt.rgba(LockTheme.background.r, LockTheme.background.g, LockTheme.background.b, 0.5)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(LockTheme.background.r, LockTheme.background.g, LockTheme.background.b, 0.85)
            }
        }
    }
    // Darken the corners so the middle reads as lit.
    Shape {
        anchors.fill: parent
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: root.width / 2
                centerY: root.height * 0.45
                centerRadius: Math.hypot(root.width, root.height) * 0.6
                focalX: centerX
                focalY: centerY
                GradientStop {
                    position: 0.35
                    color: "transparent"
                }
                GradientStop {
                    position: 1
                    color: Qt.rgba(0, 0, 0, 0.45)
                }
            }
            PathRectangle {
                width: root.width
                height: root.height
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: password.forceActiveFocus()
    }

    Column {
        id: clockColumn
        visible: root.prompt
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * 0.16 + (shown ? 0 : -24)
        opacity: shown ? 1 : 0
        property bool shown: false
        Component.onCompleted: shown = true
        Behavior on y {
            NumberAnimation {
                duration: 900
                easing.type: Easing.OutCubic
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: 900
            }
        }
        spacing: 10
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.6)
            shadowBlur: 1
            blurMax: 48
            shadowVerticalOffset: 8
        }
        Row {
            id: time
            readonly property real size: Math.min(150, root.height / 7)
            anchors.horizontalCenter: parent.horizontalCenter
            LockText {
                id: hours
                text: Qt.formatDateTime(clock.date, LockTheme.use24Hour ? "HH" : "h")
                font.family: LockTheme.monoFont
                font.pixelSize: time.size
                font.weight: Font.DemiBold
            }
            // Two dots centred on the digits' height and on the gap between
            // their ink; a ':' glyph sits on the lowercase height and looks
            // low next to numerals.
            Item {
                id: colon
                readonly property real middle: hours.baselineOffset - hourInk.tightBoundingRect.height / 2
                readonly property real dot: time.size * 0.085
                // Hours' ink ends before its advance (negative letter spacing);
                // minutes' ink starts after its left bearing.
                readonly property real centre: (width + hourInk.tightBoundingRect.right - hours.width + minuteInk.tightBoundingRect.left) / 2
                width: time.size * 0.3
                height: hours.height
                opacity: clock.seconds % 2 === 0 ? 1 : 0.35
                Behavior on opacity {
                    NumberAnimation {
                        duration: 400
                    }
                }
                TextMetrics {
                    id: hourInk
                    font: hours.font
                    text: hours.text
                }
                TextMetrics {
                    id: minuteInk
                    font: minutes.font
                    text: minutes.text
                }
                Repeater {
                    model: [-1, 1]
                    Rectangle {
                        required property int modelData
                        width: colon.dot
                        height: colon.dot
                        radius: width / 2 // round: colon
                        x: colon.centre - width / 2
                        y: colon.middle + modelData * time.size * 0.17 - height / 2
                        color: LockTheme.accent
                    }
                }
            }
            LockText {
                id: minutes
                text: Qt.formatDateTime(clock.date, "mm")
                font.family: LockTheme.monoFont
                font.pixelSize: time.size
                font.weight: Font.Light
                color: LockTheme.accent
            }
        }
        LockText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "dddd d MMMM").toLowerCase()
            color: LockTheme.muted
            font.family: LockTheme.monoFont
            font.pixelSize: 16
        }
    }

    ColumnLayout {
        id: login
        visible: root.prompt
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * 0.52 + (shown ? 0 : 40)
        opacity: shown ? 1 : 0
        property bool shown: false
        Component.onCompleted: entrance.start()
        Timer {
            id: entrance
            interval: 200
            onTriggered: login.shown = true
        }
        Behavior on y {
            NumberAnimation {
                duration: 900
                easing.type: Easing.OutBack
                easing.overshoot: 1.2
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: 700
            }
        }
        spacing: 14

        Item {
            id: ringBox
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: ring.implicitWidth
            implicitHeight: ring.implicitHeight
            transform: Translate {
                id: shakeOffset
            }
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.5)
                shadowBlur: 1
                blurMax: 40
                shadowVerticalOffset: 6
            }
            LockRing {
                id: ring
                anchors.fill: parent
                hasInput: password.text.length > 0
                busy: root.busy
            }
            ClippingRectangle {
                anchors.centerIn: parent
                width: 112
                height: 112
                radius: 56 // round: avatar
                color: LockTheme.surface
                LockText {
                    anchors.centerIn: parent
                    visible: face.status !== Image.Ready
                    text: (Quickshell.env("USER") || "?").charAt(0).toUpperCase()
                    color: LockTheme.accent
                    font.pixelSize: 44
                    font.weight: Font.Bold
                }
                Image {
                    id: face
                    anchors.fill: parent
                    source: "file://" + Quickshell.env("HOME") + "/.face"
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 224
                    sourceSize.height: 224
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: password.text.length > 0 ? root.submit() : password.forceActiveFocus()
            }
            SequentialAnimation {
                id: shake
                NumberAnimation {
                    target: shakeOffset
                    property: "x"
                    to: -14
                    duration: 50
                }
                NumberAnimation {
                    target: shakeOffset
                    property: "x"
                    to: 12
                    duration: 70
                }
                NumberAnimation {
                    target: shakeOffset
                    property: "x"
                    to: -8
                    duration: 60
                }
                NumberAnimation {
                    target: shakeOffset
                    property: "x"
                    to: 5
                    duration: 50
                }
                NumberAnimation {
                    target: shakeOffset
                    property: "x"
                    to: 0
                    duration: 50
                }
            }
        }
        LockText {
            Layout.alignment: Qt.AlignHCenter
            text: root.preview ? "preview" : Quickshell.env("USER")
            font.family: LockTheme.monoFont
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }
        LockText {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: 420
            visible: root.busy || root.failed || password.text.length === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.busy ? "checking" : root.failed ? root.context.status : "type your password"
            color: root.failed ? LockTheme.red : LockTheme.muted
            font.family: LockTheme.monoFont
            font.pixelSize: 12
        }
        // The keys that work now, as chips (the shell's footer style).
        Row {
            Layout.alignment: Qt.AlignHCenter
            visible: !root.busy && password.text.length > 0
            spacing: 14
            Repeater {
                model: [["enter", root.greeter ? "log in" : "unlock"], ["esc", "clear"]]
                Row {
                    id: hint
                    required property var modelData
                    spacing: 6
                    Rectangle {
                        width: Math.max(18, keyLabel.implicitWidth + 10)
                        height: 18
                        radius: 4
                        color: Qt.rgba(LockTheme.surface.r, LockTheme.surface.g, LockTheme.surface.b, 0.85)
                        LockText {
                            id: keyLabel
                            anchors.centerIn: parent
                            text: hint.modelData[0]
                            color: LockTheme.muted
                            font.family: LockTheme.monoFont
                            font.pixelSize: 11
                        }
                    }
                    LockText {
                        height: 18
                        verticalAlignment: Text.AlignVCenter
                        text: hint.modelData[1]
                        color: LockTheme.muted
                        font.family: LockTheme.monoFont
                        font.pixelSize: 11
                    }
                }
            }
        }
        // Input. Invisible for passwords (the ring is the feedback); shown as
        // a field for prompts that echo, such as one-time codes.
        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 300
            implicitHeight: password.echoMode === TextInput.Normal ? 48 : 1
            Rectangle {
                anchors.fill: parent
                visible: password.echoMode === TextInput.Normal
                radius: 6
                color: Qt.rgba(LockTheme.surface.r, LockTheme.surface.g, LockTheme.surface.b, 0.72)
                border.width: password.activeFocus ? 2 : 0
                border.color: LockTheme.accent
            }
            Controls.TextField {
                id: password
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                opacity: echoMode === TextInput.Normal ? 1 : 0
                color: LockTheme.foreground
                font.family: LockTheme.font
                font.pixelSize: 15
                background: null
                padding: 0
                verticalAlignment: TextInput.AlignVCenter
                echoMode: root.context.responseVisible ? TextInput.Normal : TextInput.Password
                enabled: !root.context.busy || root.context.responseRequired
                focus: true
                property int previousLength: 0
                onTextChanged: {
                    if (text.length > previousLength)
                        ring.hit("key");
                    else if (text.length < previousLength && text.length > 0)
                        ring.hit("back");
                    previousLength = text.length;
                }
                Component.onCompleted: forceActiveFocus()
                onEnabledChanged: if (enabled)
                    forceActiveFocus()
                onAccepted: root.submit()
                Keys.onEscapePressed: {
                    clear();
                    root.context.cancel();
                }
                Connections {
                    target: root.context
                    function onResponseRequiredChanged() {
                        if (root.context.responseRequired)
                            password.forceActiveFocus();
                    }
                    function onBusyChanged() {
                        if (!root.context.busy)
                            password.forceActiveFocus();
                    }
                }
            }
        }
    }

    // A group in the bar's shape: radius 12, no outline.
    component GlassCard: Item {
        property real radius: 12
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.45)
            shadowBlur: 0.8
            blurMax: 48
            shadowVerticalOffset: 4
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Qt.rgba(LockTheme.surface.r, LockTheme.surface.g, LockTheme.surface.b, 0.78)
        }
    }
    GlassCard {
        id: media
        visible: root.prompt && root.player !== null && (root.player.trackTitle || "").length > 0
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 28
        width: Math.min(380, root.width / 3)
        height: 72
        RowLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 12
            ClippingRectangle {
                implicitWidth: 52
                implicitHeight: 52
                radius: 4 // concentric in the 12 px card at a 10 px inset
                color: LockTheme.surface
                LockIcon {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    name: "music"
                    size: 22
                    color: LockTheme.muted
                }
                Image {
                    id: art
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 112
                    sourceSize.height: 112
                    asynchronous: true
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                LockText {
                    Layout.fillWidth: true
                    text: root.player?.trackTitle ?? ""
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                LockText {
                    Layout.fillWidth: true
                    text: root.player?.trackArtist ?? ""
                    color: LockTheme.muted
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }
            Repeater {
                model: [["skip-back", "previous"], [root.player?.isPlaying ? "pause" : "play", "togglePlaying"], ["skip-forward", "next"]]
                Item {
                    id: mediaButton
                    required property var modelData
                    implicitWidth: 36
                    implicitHeight: 36
                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        color: mediaArea.containsMouse ? Qt.rgba(LockTheme.foreground.r, LockTheme.foreground.g, LockTheme.foreground.b, 0.1) : "transparent"
                    }
                    LockIcon {
                        anchors.centerIn: parent
                        name: mediaButton.modelData[0]
                        size: 18
                    }
                    MouseArea {
                        id: mediaArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.player?.[mediaButton.modelData[1]]()
                    }
                }
            }
        }
    }
    GlassCard {
        visible: root.prompt
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 28
        width: statusRow.implicitWidth + 28
        height: 40
        RowLayout {
            id: statusRow
            anchors.centerIn: parent
            spacing: 10
            LockIcon {
                visible: root.battery.isPresent
                name: root.battery.state === UPowerDeviceState.Charging ? "battery-charging" : "battery"
                size: 18
                color: root.battery.percentage < 0.15 ? LockTheme.red : LockTheme.foreground
            }
            LockText {
                visible: root.battery.isPresent
                text: Math.round(root.battery.percentage * 100) + "%"
                font.family: LockTheme.monoFont
                font.pixelSize: 12
            }
            Rectangle {
                visible: root.battery.isPresent
                implicitWidth: 1
                implicitHeight: 20
                color: Qt.rgba(LockTheme.foreground.r, LockTheme.foreground.g, LockTheme.foreground.b, 0.15)
            }
            LockIcon {
                name: "lock"
                size: 18
                color: LockTheme.accent
            }
            LockText {
                text: root.greeter ? "f1 · text login" : root.preview ? "preview · not locked" : "locked"
                color: LockTheme.muted
                font.family: LockTheme.monoFont
                font.pixelSize: 12
            }
        }
    }
}
