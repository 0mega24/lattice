pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import "frame.js" as Frame

// What lies behind the prompt: the live session, going out of focus, or the wallpaper with the big
// clock behind its subject. The clock takes the settings of the desktop's one.
Item {
    id: root
    property url snapshot: ""
    property bool clockShown: true
    // The first frame does not wait for the wallpaper.
    property bool later: false
    // 1: locked. 0: the plain desktop, for the way in and out.
    property real veil: 1
    readonly property bool picture: LockTheme.picture
    readonly property color ink: picture ? "#f7f7f7" : LockTheme.foreground
    readonly property color ground: picture ? "black" : LockTheme.background
    readonly property real dim: LockTheme.settings.lockDim ?? 0.5
    readonly property bool live: !picture && desktop.status === Image.Ready

    // The shell's place for this picture, so it lies on the desktop's clock, or the upper middle.
    readonly property var known: LockTheme.desktop.picture === LockTheme.wallpaper ? LockTheme.desktop : null
    readonly property var place: known?.place || ({
            x: 0.5,
            y: 0.36,
            size: LockTheme.settings.clockSize ?? 0.24
        })
    readonly property bool cut: picture && (known?.map ?? "") !== "" && map.status === Image.Ready

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Image {
        id: desktop
        anchors.fill: parent
        source: root.picture ? "" : root.snapshot
        visible: root.live && root.veil < 1
        fillMode: Image.PreserveAspectCrop
        // Loaded before the first frame (about 0.1 s for 4K), so the wallpaper does not flash first.
        asynchronous: false
        cache: false
        mipmap: true
    }
    Image {
        id: wallpaper
        readonly property var part: Frame.crop(implicitWidth, implicitHeight, root.width, root.height, LockTheme.settings.wallpaperFrames?.[LockTheme.wallpaper] ?? LockTheme.settings.wallpaperFrames?.[LockTheme.wallpaper.split("/").pop()] ?? null)
        source: !root.live && LockTheme.wallpaper ? "file://" + LockTheme.wallpaper : ""
        visible: root.picture && status === Image.Ready
        asynchronous: root.later || !root.picture
        width: root.width / part[2]
        height: root.height / part[3]
        x: -part[0] * width
        y: -part[1] * height
        fillMode: Image.Stretch
    }
    // Snapshots arrive raw from the lock-capture helper and are blurred here, on the GPU (on the CPU
    // it held up the lock and spun the fans). At a quarter size, so that the blur is wide enough to
    // hide text.
    ShaderEffectSource {
        id: small
        sourceItem: root.live ? desktop : wallpaper
        textureSize: Qt.size(Math.max(1, root.width / 4), Math.max(1, root.height / 4))
        visible: false
    }
    MultiEffect {
        width: root.width / 4
        height: root.height / 4
        scale: 4
        transformOrigin: Item.TopLeft
        visible: !root.picture && (root.live || wallpaper.status === Image.Ready)
        opacity: root.live ? root.veil : 1
        source: small
        autoPaddingEnabled: false
        blurEnabled: true
        blur: LockTheme.settings.lockBlur ?? 1
        blurMax: 48
    }
    Rectangle {
        anchors.fill: parent
        opacity: root.veil
        gradient: Gradient {
            GradientStop {
                position: 0
                color: LockTheme.alpha(root.ground, root.dim * (root.picture ? 0.3 : 0.7))
            }
            GradientStop {
                position: 0.4
                color: LockTheme.alpha(root.ground, root.picture ? 0 : root.dim)
            }
            GradientStop {
                position: 0.6
                color: LockTheme.alpha(root.ground, root.picture ? 0 : root.dim)
            }
            GradientStop {
                position: 1
                color: LockTheme.alpha(root.ground, Math.min(1, root.dim * (root.picture ? 1.3 : 1.5)))
            }
        }
    }

    TextMetrics {
        id: digits
        font {
            family: LockTheme.faces.clock.family
            weight: LockTheme.faces.clock.weight
            variableAxes: LockTheme.faces.clock.axes
            pixelSize: 100
        }
        text: "0"
    }
    Image {
        id: map
        source: root.picture && root.known?.map || ""
        visible: false
    }
    Item {
        id: face
        readonly property real cap: root.place.size * root.height
        readonly property real pixels: Math.max(10, cap / Math.max(0.1, digits.tightBoundingRect.height / 100))
        // Room for the shadow and for letters that reach over their box.
        readonly property real room: cap * 0.3
        visible: root.clockShown
        opacity: root.veil * (LockTheme.settings.clockOpacity ?? 1)
        width: time.implicitWidth + 2 * room
        height: cap + 2 * room
        x: Math.round(root.place.x * root.width - width / 2)
        y: Math.round(root.place.y * root.height - height / 2)
        Text {
            id: time
            anchors.fill: parent
            visible: false
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.StyledText
            readonly property string now: Qt.formatTime(clock.date, LockTheme.use24Hour ? "HH:mm" : "h:mm")
            text: LockTheme.settings.clockAccent === false ? now : now.replace(":", `<font color="${LockTheme.accent}">:</font>`)
            color: root.ink
            font.family: digits.font.family
            font.weight: digits.font.weight
            font.variableAxes: digits.font.variableAxes
            font.pixelSize: face.pixels
            font.letterSpacing: face.pixels * (LockTheme.settings.clockSpacing ?? 0)
        }
        MultiEffect {
            id: shaded
            anchors.fill: parent
            source: time
            visible: !root.cut
            shadowEnabled: LockTheme.settings.clockShadow > 0
            shadowOpacity: LockTheme.settings.clockShadow ?? 0
            shadowColor: "black"
            shadowBlur: 1
            shadowVerticalOffset: 3
            blurMax: 40
        }
        ShaderEffectSource {
            id: flat
            sourceItem: shaded
            hideSource: root.cut
            visible: false
        }
        ShaderEffect {
            anchors.fill: parent
            visible: root.cut
            property var source: flat
            property var map: map
            property vector4d place: Qt.vector4d(face.x / root.width, face.y / root.height, face.width / root.width, face.height / root.height)
            property vector4d crop: Qt.vector4d(wallpaper.part[0], wallpaper.part[1], wallpaper.part[2], wallpaper.part[3])
            property real scale: root.width / Math.max(1, map.implicitWidth * wallpaper.part[2])
            property real soft: 1
            fragmentShader: Qt.resolvedUrl("depth.frag.qsb")
        }
    }
}
