import QtQuick
import qs.services
import "frame.js" as Frame

// What `source` shows, behind the subject of the wallpaper. `place` is where this item is on the screen, as parts of it.
Item {
    id: root
    property var source
    property var screen
    property vector4d place: Qt.vector4d(0, 0, 1, 1)
    property bool on: true
    // The map of what covers it: the clock's, or DeepClock.mapOf a layer.
    property string by: DeepClock.map
    readonly property bool ready: on && map.status === Image.Ready && cut.status === Image.Ready
    visible: ready
    Image {
        id: map
        source: root.on && root.by ? root.by + DeepClock.fresh : ""
        asynchronous: true
        visible: false
    }
    Image {
        id: cut
        source: root.on && root.by ? root.by.replace(/png$/, "cut.png") + DeepClock.fresh : ""
        asynchronous: true
        visible: false
    }
    // TEST: what covers moves with the picture.
    readonly property string depthOf: (by.match(/\.(near|middle|far)\.png$/) ?? [])[1] ?? (DeepClock.cuts.near ? "near" : "far")
    Image {
        id: inside
        source: Stage.deep && root.on && root.by ? Wallpapers.mapUrl(DeepClock.picture).replace(/png$/, "d0.png") : ""
        asynchronous: true
        visible: false
    }
    ShaderEffect {
        anchors.fill: parent
        property var inside: inside.status === Image.Ready ? inside : cut
        property point lean: inside.status === Image.Ready ? Qt.point(Stage.lean.x / wide * part[2], Stage.lean.y / (root.screen?.height ?? 1) * part[3]) : Qt.point(0, 0)
        property vector3d which: Qt.vector3d(root.depthOf === "near" ? 1 : 0, root.depthOf === "middle" ? 1 : 0, root.depthOf === "far" ? 1 : 0)
        readonly property real wide: root.screen?.width ?? 1
        readonly property var part: Frame.crop(map.implicitWidth, map.implicitHeight, wide, root.screen?.height ?? 1, Wallpapers.viewFor(DeepClock.picture))
        property var source: root.source
        property var map: map
        property var cut: cut
        property vector4d place: root.place
        property vector4d crop: Qt.vector4d(part[0], part[1], part[2], part[3])
        property real scale: wide / Math.max(1, map.implicitWidth * part[2])
        property real grow: DeepClock.outline
        property real feather: DeepClock.feather
        property real lines: DeepClock.style === "lines" ? 1 : 0
        fragmentShader: Qt.resolvedUrl("shaders/subject.frag.qsb")
    }
}
