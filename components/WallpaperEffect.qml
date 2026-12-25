import QtQuick
import qs.config
import qs.theme
import qs.services
import "frame.js" as Frame

// Rain, snow, mist, smoke, motes or an aurora over the wallpaper, in three planes that go behind what is near and far in the picture
// (scripts/wallmap). It moves in steps and not with each frame of the screen: every step draws the wallpaper, and the glass over
// it, again. It stands still while nobody sees it, and it is gone on battery unless Config.effectRateBattery says otherwise. The
// clock, the level and the pointer are those of services/Stage.qml, so it goes on from one screen to the next.
Item {
    id: root
    // The picture under it, whether that is at rest, and whether somebody sees it.
    property string picture: ""
    property bool calm: true
    property bool seen: true
    property var screen

    readonly property var own: Config.wallpaperEffects[picture.split("/").pop()] ?? {}
    readonly property string asked: own.effect ?? Config.wallpaperEffect
    readonly property string effect: asked !== "weather" ? asked : ({
            drizzle: "rain",
            rain: "rain",
            storm: "rain",
            snow: "snow",
            fog: "mist"
        })[Weather.kind] ?? "off"
    readonly property real amount: (own.amount ?? Config.effectAmount) * (asked === "weather" && Weather.kind === "drizzle" ? 0.5 : 1)
    readonly property string depth: own.layer ?? Config.effectLayer
    readonly property bool on: Stage.effects.indexOf(effect) > 1 && Stage.rate > 0 && calm && Stage.on(Config.effectScreens, screen?.name ?? "")
    // Smoke is only there while something is left of what the pointer did.
    readonly property bool moves: visible && seen && (effect !== "smoke" || !on || smoke.alive)

    // The pointer does something here.
    readonly property bool stirs: wake.visible || smoke.visible

    // What covers the planes: with "depth" two different layers of the picture, else the same one.
    readonly property bool mapped: depth !== "front" && picture === DeepClock.picture && DeepClock.map !== ""
    readonly property string near: depth !== "depth" ? depth : DeepClock.cuts.near ? "near" : "subject"
    readonly property string far: depth !== "depth" ? depth : ["far", "middle"].find(n => DeepClock.cuts[n]) ?? near

    visible: opacity > 0
    opacity: on ? 1 : 0
    Behavior on opacity {
        Anim {
            duration: Motion.slow2
        }
    }

    Uses {
        on: root.moves
        count: by => Stage.users += by
    }
    Connections {
        target: Stage
        enabled: root.moves
        function onStepped(by) {
            wake.step(by);
            smoke.step(by);
            shader.time = Stage.time;
            shader.level = Stage.level;
        }
    }
    Wake {
        id: wake
        anchors.fill: parent
        screen: root.screen
        visible: root.on && root.seen && Config.effectPointer && root.effect !== "smoke"
        // Its source must be in the scene, and nobody sees it there.
        z: -1
    }

    Smoke {
        id: smoke
        anchors.fill: parent
        screen: root.screen
        visible: root.on && root.seen && root.effect === "smoke"
        z: -1
    }

    component Cut: Image {
        property string by: ""
        source: root.visible && root.mapped ? DeepClock.mapOf(by).replace(/png$/, "cut.png") + DeepClock.fresh : ""
        asynchronous: true
        visible: false
    }
    Cut {
        id: nearCut
        by: root.near
    }
    Cut {
        id: farCut
        by: root.far
    }
    ShaderEffect {
        id: shader
        anchors.fill: parent
        // The last one stays while it fades out.
        property string kind: "rain"
        readonly property string next: root.on ? root.effect : ""
        onNextChanged: if (next)
            kind = next
        property real time: 0
        property real amount: root.amount
        property real level: 0
        property real open: root.depth === "depth" || root.depth === "front" ? 1 : 0
        property real covers: root.mapped && nearCut.status === Image.Ready && farCut.status === Image.Ready ? 1 : 0
        property size res: Qt.size(width / Stage.unit, height / Stage.unit)
        property point from: Qt.point(((root.screen?.x ?? 0) - (Stage.first?.x ?? 0)) / Stage.unit, ((root.screen?.y ?? 0) - (Stage.first?.y ?? 0)) / Stage.unit)
        property point lean: Qt.point(Stage.lean.x / Stage.unit, Stage.lean.y / Stage.unit)
        property real stirs: (kind === "smoke" ? smoke.alive : wake.alive) ? 1 : 0
        property Item trail: kind === "smoke" ? smoke.picture : wake.picture
        property color tint: Colors.accent
        readonly property var part: Frame.crop(nearCut.implicitWidth, nearCut.implicitHeight, width, height, Wallpapers.viewFor(root.picture))
        property vector4d crop: Qt.vector4d(part[0], part[1], part[2], part[3])
        property Item nearCut: nearCut
        property Item farCut: farCut
        fragmentShader: Qt.resolvedUrl("shaders/" + kind + ".frag.qsb")
    }
}
