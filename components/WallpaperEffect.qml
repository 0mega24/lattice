import QtQuick
import Quickshell.Services.UPower
import qs.config
import qs.theme
import qs.services
import "frame.js" as Frame

// Rain, snow, mist, motes or an aurora over the wallpaper, in three planes that go behind what is near and far in the picture
// (scripts/wallmap). It moves in steps and not with each frame of the screen: every step draws the wallpaper, and the glass over
// it, again. It stands still while nobody sees it, and it is gone on battery unless Config.effectRateBattery says otherwise.
Item {
    id: root
    property string output: ""
    // The picture under it, and whether that is at rest.
    property string picture: ""
    property bool calm: true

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
    readonly property int rate: Motion.reduced ? 0 : UPower.onBattery ? Config.effectRateBattery : Config.effectRate
    readonly property bool on: ["rain", "snow", "mist", "motes", "aurora"].includes(effect) && rate > 0 && calm
    readonly property bool moves: visible && !Shale.away && !Shale.session.locked && !Shale.coveredOn(output)
    readonly property bool music: moves && Config.effectFollows === "music"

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
        on: root.music
        count: by => Audio.meterUsers += by
    }
    Uses {
        on: root.moves && Config.effectFollows === "load"
        count: by => SystemStats.users += by
    }
    readonly property real target: Config.effectFollows === "music" ? (Audio.audible ? Audio.levels[0] : 0) : Config.effectFollows === "load" ? Math.max(0, ...SystemStats.loads.map(l => SystemStats.history[l.key]?.slice(-1)[0] ?? 0)) / 100 : 0.5

    Timer {
        property real last: 0
        interval: 1000 / Math.max(1, root.rate)
        repeat: true
        running: root.moves
        onRunningChanged: last = 0
        onTriggered: {
            const now = Date.now(), step = last ? Math.min(0.2, (now - last) / 1000) : 0;
            last = now;
            // shortcut: starts over after three hours of movement, with one jump; the shaders lose precision with a large time.
            shader.time = (shader.time + step) % 10800;
            shader.level += (root.target - shader.level) * Math.min(1, step * 6);
        }
    }

    component Cut: Image {
        property string by: ""
        source: root.visible && root.mapped ? DeepClock.mapOf(by).replace(/png$/, "cut.png") : ""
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
        property size res: Qt.size(1080 * width / Math.max(1, height), 1080)
        property color tint: Colors.accent
        readonly property var part: Frame.crop(nearCut.implicitWidth, nearCut.implicitHeight, width, height, Wallpapers.viewFor(root.picture))
        property vector4d crop: Qt.vector4d(part[0], part[1], part[2], part[3])
        property Item nearCut: nearCut
        property Item farCut: farCut
        fragmentShader: Qt.resolvedUrl("shaders/" + kind + ".frag.qsb")
    }
}
