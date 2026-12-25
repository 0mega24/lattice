import QtQuick
import Quickshell
import qs.theme
import qs.services
import "frame.js" as Frame

// TEST: the wallpaper as plates in depth that move with the pointer, with a light and fog between them. LATTICE_DEEP="shift,light,fog".
Item {
    id: root
    property string picture
    property var screen
    property bool seen: true
    property bool calm: true
    readonly property var deep: Stage.deep
    readonly property bool ready: picture !== "" && [p0, p1, p2, p3, d0, d1].every(i => i.status === Image.Ready)
    visible: deep !== null && ready && calm
    Uses {
        on: root.visible && root.seen
        count: by => Stage.users += by
    }
    component Plate: Image {
        property string part
        source: root.deep && root.picture ? Wallpapers.mapUrl(root.picture).replace(/png$/, part + ".png") : ""
        asynchronous: true
        visible: false
    }
    Plate {
        id: p0
        part: "p0"
    }
    Plate {
        id: p1
        part: "p1"
    }
    Plate {
        id: p2
        part: "p2"
    }
    Plate {
        id: p3
        part: "p3"
    }
    Plate {
        id: d0
        part: "d0"
    }
    Plate {
        id: d1
        part: "d1"
    }
    ShaderEffect {
        anchors.fill: parent
        blending: false
        readonly property var part: Frame.crop(p3.implicitWidth, p3.implicitHeight, width, height, Wallpapers.viewFor(root.picture))
        property real time: Stage.time
        property vector4d crop: Qt.vector4d(part[0], part[1], part[2], part[3])
        property point lean: Qt.point(Stage.lean.x / Math.max(1, width) * part[2], Stage.lean.y / Math.max(1, height) * part[3])
        property size res: Qt.size(width / Stage.unit, height / Stage.unit)
        property point lamp: Stage.lamp
        property real light: root.deep?.[1] ?? 0
        property real fog: root.deep?.[2] ?? 0
        property color tint: Colors.accent
        property Item p0: p0
        property Item p1: p1
        property Item p2: p2
        property Item p3: p3
        property Item d0: d0
        property Item d1: d1
        fragmentShader: Qt.resolvedUrl("shaders/deep.frag.qsb")
    }
}
