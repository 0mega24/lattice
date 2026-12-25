import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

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
    visible: DeepClock.screen !== null && face.opacity > 0 && !again
    // The last one that opens lies on top: after a graph that was turned on it opens once more.
    property bool again: false
    readonly property bool graph: Config.loadLayer !== "off"
    onGraphChanged: if (graph) {
        again = true;
        Qt.callLater(() => again = false);
    }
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
        readonly property bool open: Widgets.editing || Config.desktopWidgets === "always" || (Config.desktopWidgets === "desktop" && !Shale.coveredOn(win.screen?.name ?? ""))
        // Steps out while a new wallpaper comes in.
        readonly property bool under: !Widgets.editing && Cover.hides(win.screen?.name ?? "", win.box, 0.2)
        opacity: open && !under && DeepClock.on && !Wallpapers.changing ? Config.clockOpacity : 0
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
            // Smooth at any size: the others cut large round digits into straight lines.
            renderType: Text.CurveRendering
            text: Config.clockAccent ? DeepClock.text.replace(":", `<font color="${Colors.accent}">:</font>`) : DeepClock.text
            color: Colors.shade(Colors.baseSat * 0.6, 0.97)
            font.family: DeepClock.face.family
            font.weight: DeepClock.face.weight
            font.variableAxes: DeepClock.face.variableAxes
            font.features: DeepClock.face.features
            font.pixelSize: Math.max(10, win.pixels)
            font.letterSpacing: win.pixels * Config.clockSpacing
        }
        Item {
            id: shaded
            anchors.fill: parent
            visible: !DeepClock.masked
            // It leans away from the pointer as far as its layer does.
            readonly property real lean: Widgets.editing ? 0 : Stage.weight(DeepClock.masked ? DeepClock.behind : "")
            MultiEffect {
                x: Stage.lean.x * shaded.lean
                y: Stage.lean.y * shaded.lean
                width: parent.width
                height: parent.height
                source: time
                // The window has room for the shadow. The automatic padding keeps an old size after a screen change.
                autoPaddingEnabled: false
                shadowEnabled: Config.clockShadow > 0
                shadowOpacity: Config.clockShadow
                shadowColor: "black"
                shadowBlur: 1
                shadowVerticalOffset: 3
                blurMax: 40
            }
        }
        ShaderEffectSource {
            id: flat
            sourceItem: shaded
            hideSource: DeepClock.masked
            visible: false
        }
        Behind {
            anchors.fill: parent
            on: DeepClock.masked
            source: flat
            screen: win.screen
            // An unplugged screen is null for a moment.
            readonly property size whole: Qt.size(win.screen?.width || 1, win.screen?.height || 1)
            place: Qt.vector4d(win.margins.left / whole.width, win.margins.top / whole.height, win.width / whole.width, win.height / whole.height)
        }
        Brackets {
            anchors.fill: parent
            anchors.margins: win.room - 12
            visible: Widgets.editing && (win.selected || Widgets.under === "deep")
            color: Colors.alpha(Colors.wallInk, win.selected ? 1 : 0.5)
        }
    }
}
