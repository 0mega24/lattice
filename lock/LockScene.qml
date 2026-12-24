pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import "../components/frame.js" as Frame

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
    readonly property real dim: LockTheme.settings.lockDim ?? 0.4
    readonly property bool live: !picture && desktop.status === Image.Ready

    // The shell's place for this picture, so it lies on the desktop's clock, or the upper middle.
    readonly property var known: LockTheme.desktop.picture === LockTheme.wallpaper ? LockTheme.desktop : null
    readonly property bool placed: !!known?.place
    readonly property var place: known?.place || ({
            x: 0.5,
            y: 0.36,
            size: LockTheme.settings.clockSize ?? 0.24
        })
    // Where the clock goes as `forward` goes to 1: its middle, and the height of its digits, in pixels.
    property vector3d front
    property real forward: 1
    // The width of the digits for a height of 1.
    readonly property real aspect: line.advanceWidth / 100 / face.tall + 5 * (LockTheme.settings.clockSpacing ?? 0) / face.tall
    readonly property bool cut: picture && (known?.map ?? "") !== "" && map.status === Image.Ready && covers.status === Image.Ready

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Image {
        id: desktop
        anchors.fill: parent
        source: root.picture ? "" : root.snapshot
        visible: root.live && root.veil < 1 && !clear.visible
        fillMode: Image.PreserveAspectCrop
        // Loaded before the first frame (about 0.1 s for 4K), so the wallpaper does not flash first.
        asynchronous: false
        cache: false
        mipmap: true
    }
    Image {
        id: wallpaper
        readonly property var part: Frame.crop(implicitWidth, implicitHeight, root.width, root.height, LockTheme.settings.wallpaperFrames?.[LockTheme.wallpaper] ?? LockTheme.settings.wallpaperFrames?.[LockTheme.wallpaper.split("/").pop()] ?? null)
        source: (!root.live || root.placed) && LockTheme.wallpaper ? "file://" + LockTheme.wallpaper : ""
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
        id: wall
        sourceItem: bare.usable ? wallpaper : null
        sourceRect: Qt.rect(-wallpaper.x, -wallpaper.y, root.width, root.height)
        visible: false
    }
    ShaderEffectSource {
        id: glyphs
        sourceItem: bare.usable ? was : null
        visible: false
    }
    // The digits as they were when the picture was taken: the minute goes on.
    Text {
        id: was
        visible: false
        width: face.width
        height: face.height
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font: time.font
        Component.onCompleted: text = time.now
    }
    component Unclock: ShaderEffect {
        property real gone: 1
        width: root.width
        height: root.height
        property var source: desktop
        property var wall: wall
        property var digits: glyphs
        readonly property real wide: face.width * face.large / face.cap / root.width
        readonly property real high: face.height * face.large / face.cap / root.height
        property vector4d place: Qt.vector4d(root.place.x - wide / 2, root.place.y - high / 2, wide, high)
        property color ink: "#f7f7f7"
        property color accent: LockTheme.accent
        property vector2d texel: Qt.vector2d(2 / Math.max(1, face.width), 2 / Math.max(1, face.height))
        fragmentShader: Qt.resolvedUrl("../components/shaders/undigit.frag.qsb")
    }
    Unclock {
        id: bare
        readonly property bool usable: root.live && root.placed && wallpaper.status === Image.Ready
        visible: false
    }
    // Sharp, on the way in and out: the clock leaves its place as the other one comes forward.
    Unclock {
        id: clear
        visible: bare.usable && root.veil < 1
        gone: Math.min(1, 4 * root.forward)
    }
    ShaderEffectSource {
        id: small
        sourceItem: !root.live ? wallpaper : bare.usable ? bare : desktop
        textureSize: Qt.size(Math.max(1, root.width / 4), Math.max(1, root.height / 4))
        visible: false
    }
    MultiEffect {
        id: blurred
        width: root.width / 4
        height: root.height / 4
        scale: 4
        transformOrigin: Item.TopLeft
        visible: false
        source: small
        autoPaddingEnabled: false
        blurEnabled: true
        blur: LockTheme.settings.lockBlur ?? 0.5
        blurMax: 48
    }
    ShaderEffectSource {
        id: hazy
        sourceItem: root.picture ? null : blurred
        visible: false
        smooth: true
    }
    ShaderEffect {
        anchors.fill: parent
        visible: !root.picture && (root.live || wallpaper.status === Image.Ready)
        opacity: root.live ? root.veil : 1
        property var source: hazy
        property color shade: root.ground
        property real dim: root.dim * (root.live ? 1 : root.veil)
        property real grain: 2
        fragmentShader: Qt.resolvedUrl("../components/shaders/haze.frag.qsb")
    }
    // The picture stays clear: the words have a shadow.
    Rectangle {
        anchors.fill: parent
        visible: root.picture
        opacity: root.veil
        color: LockTheme.alpha(root.ground, root.dim * 0.2)
    }

    TextMetrics {
        id: digits
        font {
            family: LockTheme.faces.clock.family
            weight: LockTheme.faces.clock.weight
            variableAxes: LockTheme.faces.clock.axes
            features: LockTheme.faces.clock.features
            pixelSize: 100
        }
        text: "0"
    }
    TextMetrics {
        id: line
        font: digits.font
        text: time.now
    }
    Image {
        id: map
        source: root.picture && root.known?.map || ""
        visible: false
    }
    Image {
        id: covers
        source: root.picture && root.known?.map ? root.known.map.replace(/png$/, "cut.png") : ""
        visible: false
    }
    Item {
        id: face
        readonly property real tall: Math.max(0.1, digits.tightBoundingRect.height / 100)
        readonly property real large: root.place.size * root.height
        readonly property real cap: root.front.z
        readonly property real pixels: Math.max(10, cap / tall)
        readonly property real way: 1 - root.forward
        // Smaller only when the clock and the ring do not fit side by side.
        readonly property real grow: 1 + (large / Math.max(1, cap) - 1) * way
        scale: grow
        // Room for the shadow and for letters that reach over their box.
        readonly property real room: cap * 0.3
        visible: root.clockShown
        opacity: Math.min(1, 2 * root.veil) * (LockTheme.settings.clockOpacity ?? 1)
        width: time.implicitWidth + 2 * room
        height: cap + 2 * room
        x: Math.round(root.front.x + (root.place.x * root.width - root.front.x) * way - width / 2)
        y: Math.round(root.front.y + (root.place.y * root.height - root.front.y) * way - height / 2)
        Text {
            id: time
            anchors.fill: parent
            visible: false
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.StyledText
            renderType: Text.CurveRendering
            readonly property string now: Qt.formatTime(clock.date, LockTheme.use24Hour ? "HH:mm" : "h:mm ap").split(" ")[0]
            text: LockTheme.settings.clockAccent === false ? now : now.replace(":", `<font color="${LockTheme.accent}">:</font>`)
            color: root.ink
            font.family: digits.font.family
            font.weight: digits.font.weight
            font.variableAxes: digits.font.variableAxes
            font.features: digits.font.features
            font.pixelSize: face.pixels
            font.letterSpacing: face.pixels * (LockTheme.settings.clockSpacing ?? 0)
        }
        MultiEffect {
            id: shaded
            anchors.fill: parent
            source: time
            visible: !root.cut
            // It lies in front of everything now.
            shadowEnabled: true
            shadowOpacity: Math.max(LockTheme.settings.clockShadow ?? 0, root.picture ? 0 : 0.5 * root.forward)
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
            property var cut: covers
            property vector4d place: Qt.vector4d((face.x + face.width * (1 - face.grow) / 2) / root.width, (face.y + face.height * (1 - face.grow) / 2) / root.height, face.width * face.grow / root.width, face.height * face.grow / root.height)
            property vector4d crop: Qt.vector4d(wallpaper.part[0], wallpaper.part[1], wallpaper.part[2], wallpaper.part[3])
            property real scale: root.width / Math.max(1, map.implicitWidth * wallpaper.part[2])
            property real grow: root.known?.outline ?? 0
            fragmentShader: Qt.resolvedUrl("../components/shaders/behind.frag.qsb")
        }
    }
}
