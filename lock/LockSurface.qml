pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell

// The lock screen: your session out of focus with the big clock pulled in front of it, the password beside the clock,
// the date below it, and at the edge the music and the machine (battery, messages, power), all of it plain on the blur.
// Nothing has a fixed place. It follows from where the wallpaper puts the clock:
// - the clock stays exactly there; it moves or shrinks only when the screen would cut it, or the login does not fit beside it;
// - the login is to the right of the clock, or to the left when there is no room on the right;
// - without a place for the clock, the clock and the login stand in the middle of the screen together;
// - what is at the edge is at the bottom, or at the top when the clock leaves more room there.
Item {
    id: root
    required property var context
    property bool preview: false
    // The login screen (greeter.qml): other words, and `prompt: false` leaves only the wallpaper.
    property bool greeter: false
    property bool prompt: true
    onPromptChanged: if (prompt)
        entry.take()
    property url snapshot: ""
    // Start at once in the locked look: the machine is about to sleep and wakes up to this frame.
    property bool instant: false
    // The password was right: back to the plain desktop.
    property bool leaving: false

    // The pieces stand off the edge as the launcher does; on a small screen a little less.
    readonly property int off: Math.min(LockTheme.settings.launcherGap ?? 48, Math.round(height / 20))
    readonly property int gap: LockTheme.settings.pieceGap ?? 8
    readonly property int tall: 108
    function clamp(v, low, high) {
        return high < low ? (low + high) / 2 : Math.max(low, Math.min(high, v));
    }

    readonly property bool follow: (LockTheme.settings.lockFollow ?? true) && scene.placed
    readonly property real wantX: (follow ? scene.place.x : 0.5) * width
    readonly property real wantY: (follow ? scene.place.y : 0.45) * height
    readonly property real wantCap: scene.place.size * height
    readonly property real space: Math.round(clamp(wantCap * 0.22, 36, 88))
    readonly property real beside: space + entry.width + off
    readonly property real cap: Math.min(wantCap, (width - off - beside) / scene.aspect)
    readonly property real clockWide: cap * scene.aspect
    readonly property bool rightward: !follow || wantX + clockWide / 2 + beside <= width || wantX <= width / 2
    readonly property real clockX: {
        if (!follow)
            return width / 2 - (space + entry.width) / 2;
        const start = clockWide / 2 + (rightward ? off : beside), end = width - clockWide / 2 - (rightward ? beside : off);
        return clamp(wantX, start, end);
    }
    // The date below the clock.
    readonly property real foot: Math.round(clamp(cap * 0.12, 16, 32))
    readonly property real words: Math.round(clamp(cap * 0.085, 15, 26))
    readonly property real half: Math.max(cap, entry.height) / 2
    readonly property real under: Math.max(half, cap / 2 + foot + words * 1.3 + 26)
    readonly property real strip: off + tall + 3 * gap
    readonly property bool low: height - wantY - under >= Math.min(strip, wantY - half)
    readonly property real clockY: Math.round(clamp(wantY, half + (low ? off : strip), height - under - (low ? strip : off)))

    Rectangle {
        anchors.fill: parent
        color: LockTheme.background
    }
    property bool settled: instant
    property real fade: settled && !leaving ? 1 : 0
    Behavior on fade {
        NumberAnimation {
            duration: LockTheme.slow
            easing.type: Easing.OutCubic
        }
    }
    // Once each way, with the time at which the fade began. The first frame comes late, and the fade can jump at it: the second
    // one tells the truth.
    signal fading(real at)
    property int steps: 0
    property bool told: instant // that it is locked
    onFadeChanged: {
        const done = leaving ? 1 - fade : fade;
        if (told === leaving && (++steps > 1 || done === 1)) {
            told = !leaving;
            steps = 0;
            fading(Date.now() - (1 - Math.pow(1 - done, 1 / 3)) * LockTheme.slow);
        }
    }
    // The screen shows a frame in the locked look: nothing of the desktop can be read.
    property int frames: 0
    readonly property bool covered: frames > 1
    Component.onCompleted: settled = true
    LockScene {
        id: scene
        anchors.fill: parent
        snapshot: root.snapshot
        clockShown: root.prompt
        later: root.instant
        front: Qt.vector3d(root.clockX, root.clockY, root.cap)
        forward: root.rise
        // Not a Behavior that `instant` turns off: a fade that runs would run on.
        veil: root.instant && !root.leaving ? 1 : root.fade
        onVeilChanged: root.frames = 0
    }
    // Swaps are reported late: the first one can be of a frame from before the veil was closed.
    Connections {
        target: root.covered || scene.veil < 1 ? null : root.Window.window
        function onFrameSwapped() {
            root.frames++;
            root.Window.window.update();
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: entry.take()
    }

    // The rest comes in a little later than the screen goes out of focus, and is gone before it is clear.
    property real rise: instant ? 1 : 0
    readonly property bool up: settled && !leaving && prompt
    onUpChanged: Qt.callLater(raise.restart)
    NumberAnimation {
        id: raise
        target: root
        property: "rise"
        to: root.up ? 1 : 0
        duration: root.up ? LockTheme.slow * 1.6 : LockTheme.slow * 0.6
        easing.type: root.up ? Easing.OutQuint : Easing.InOutCubic
    }
    onInstantChanged: if (instant && up) {
        raise.stop();
        rise = 1;
    }

    // On the sharp wallpaper: a soft shadow, so light words and icons can be read on a light sky.
    component Shade: MultiEffect {
        autoPaddingEnabled: false
        paddingRect: Qt.rect(24, 24, 24, 24)
        shadowEnabled: true
        shadowColor: "black"
        shadowBlur: 0.25
        shadowVerticalOffset: 1
    }

    LockPrompt {
        id: entry
        x: Math.round(root.clockX + (root.rightward ? root.clockWide / 2 + root.space : -root.clockWide / 2 - root.space - width))
        y: Math.round(root.clockY - height / 2)
        width: implicitWidth
        height: implicitHeight
        ink: scene.ink
        shaded: scene.picture
        ringTall: Math.round(root.clamp(root.wantCap * 0.5, 104, 280) * (LockTheme.settings.lockRingSize ?? 1))
        opacity: root.rise
        visible: root.prompt
        context: root.context
        preview: root.preview
        greeter: root.greeter
        act: power.act
        keys: event => power.key(event) || LockTheme.parts.includes("media") && musicBox.key(event)
        onDropped: power.drop()
    }

    SystemClock {
        id: day
        precision: SystemClock.Hours
    }
    Column {
        // Below the ink of the first digit.
        x: root.clockX - root.clockWide / 2 + root.cap * 0.09
        y: root.clockY + root.cap / 2 + root.foot
        visible: root.prompt
        opacity: root.rise
        spacing: 4
        LockWords {
            visible: LockTheme.parts.includes("date")
            text: Tr.date(day.date, Tr.t("date.long"))
            font.pixelSize: root.words
            strong: true
            color: scene.ink
            shaded: scene.picture
        }
        LockWords {
            visible: LockTheme.parts.includes("weather") && text !== ""
            text: LockTheme.desktop.weather ?? ""
            font.pixelSize: Math.max(15, Math.round(root.words * 0.72))
            color: scene.ink
            shaded: scene.picture
        }
    }

    // From the edge they stand at.
    readonly property real line: (low ? height - off - tall : off) + (1 - rise) * off * (low ? 1 : -1)
    LockMusic {
        id: musicBox
        x: root.off
        y: root.line
        width: Math.min(460, root.width - 2 * root.off - (powerBox.visible ? powerBox.width + 2 * root.gap : 0))
        height: root.tall
        visible: root.prompt && LockTheme.parts.includes("media") && asked && width > 300
        opacity: root.rise
        hints: entry.ctrl
        ink: scene.ink
        layer.enabled: scene.picture
        layer.effect: Shade {}
    }
    Item {
        id: powerBox
        x: root.width - root.off - width
        y: root.line
        width: machine.width
        height: root.tall
        visible: root.prompt && (power.asked || root.greeter)
        opacity: root.rise
        layer.enabled: scene.picture
        layer.effect: Shade {}
        Row {
            id: machine
            y: root.low ? parent.height - height : 0
            LockWords {
                visible: root.greeter
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: 10
                rightPadding: 10
                text: Tr.t("lock.console")
                color: scene.ink
            }
            LockPower {
                id: power
                visible: asked
                context: root.context
                ink: scene.ink
                hints: entry.ctrl
                typed: entry.typed
            }
        }
    }
}
