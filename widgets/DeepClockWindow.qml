import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import "../components/frame.js" as Frame

// The big time behind the wallpaper's subject: drawn over the wallpaper and cut along the subject,
// so the picture shows there. In the wallpaper's layer, so the cards lie on top of it.
PanelWindow {
    id: win
    readonly property bool selected: Widgets.selected.includes("deep")
    readonly property rect box: Widgets.rect("deep")
    readonly property real pixels: box.height / Math.max(0.1, DeepClock.cap)
    // Room for the shadow and for letters that reach over their box.
    readonly property int room: Math.ceil(box.height * 0.25)

    screen: DeepClock.screen ?? Quickshell.screens[0]
    visible: DeepClock.screen !== null && face.opacity > 0
    implicitWidth: Math.max(1, Math.ceil(box.width) + 2 * room)
    implicitHeight: Math.max(1, Math.ceil(box.height) + 2 * room)
    anchors {
        left: true
        top: true
    }
    margins {
        left: Math.round(box.x) - room
        top: Math.round(box.y) - room
    }
    color: "transparent"
    mask: Region {}
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: Widgets.editing ? WlrLayer.Top : WlrLayer.Background
    WlrLayershell.namespace: "quickshell-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        id: face
        anchors.fill: parent
        readonly property bool open: Widgets.editing || Config.desktopWidgets === "always" || (Config.desktopWidgets === "desktop" && !Shale.coveredFor(win.screen?.name ?? ""))
        // Steps out while a new wallpaper comes in.
        opacity: open && DeepClock.on && !Wallpapers.changing && ShellState.panel !== "session" ? Config.clockOpacity : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.slow1
            }
        }
        Text {
            id: time
            anchors.fill: parent
            visible: false
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.StyledText
            text: Config.clockAccent ? DeepClock.text.replace(":", `<font color="${Colors.accent}">:</font>`) : DeepClock.text
            color: Colors.shade(Colors.baseSat * 0.6, 0.97)
            font.family: DeepClock.face.family
            font.weight: DeepClock.face.weight
            font.variableAxes: DeepClock.face.variableAxes
            font.pixelSize: Math.max(10, win.pixels)
            font.letterSpacing: win.pixels * Config.clockSpacing
        }
        MultiEffect {
            id: shaded
            anchors.fill: parent
            source: time
            // The window has room for the shadow. The automatic padding keeps an old size after a screen change.
            autoPaddingEnabled: false
            visible: !DeepClock.masked
            shadowEnabled: Config.clockShadow > 0
            shadowOpacity: Config.clockShadow
            shadowColor: "black"
            shadowBlur: 1
            shadowVerticalOffset: 3
            blurMax: 40
        }
        ShaderEffectSource {
            id: flat
            sourceItem: shaded
            hideSource: DeepClock.masked
            visible: false
        }
        Image {
            id: mapImage
            source: DeepClock.masked ? DeepClock.map : ""
            asynchronous: true
            visible: false
        }
        ShaderEffect {
            anchors.fill: parent
            visible: DeepClock.masked && mapImage.status === Image.Ready
            readonly property var part: Frame.crop(mapImage.implicitWidth, mapImage.implicitHeight, win.screen?.width ?? 1, win.screen?.height ?? 1, Wallpapers.viewFor(DeepClock.picture))
            property var source: flat
            property var map: mapImage
            property vector4d place: Qt.vector4d(win.margins.left / win.screen.width, win.margins.top / win.screen.height, win.width / win.screen.width, win.height / win.screen.height)
            property vector4d crop: Qt.vector4d(part[0], part[1], part[2], part[3])
            property real scale: win.screen.width / Math.max(1, mapImage.implicitWidth * part[2])
            property real soft: 1
            fragmentShader: Qt.resolvedUrl("../components/shaders/depth.frag.qsb")
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: win.room - 12
            visible: Widgets.editing
            color: "transparent"
            radius: Theme.radiusPanel
            border.width: win.selected ? Theme.focusWidth : 1
            border.color: win.selected ? Colors.accent : Colors.alpha(Colors.ink, 0.3)
        }
    }
}
