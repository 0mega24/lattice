import QtQuick
import qs.services

// What the pointer leaves behind on the wallpaper: a small picture that each step makes from the one before. Red and green are how far
// things are pushed there, in units of Stage, blue how much mist is cleared away, alpha how much smoke there is. It lasts a few seconds.
Item {
    id: root
    property var screen
    readonly property size span: Qt.size(width / Stage.unit, height / Stage.unit)
    // Something is left of it.
    property bool alive: false
    readonly property alias picture: held
    property point last: Qt.point(-1, -1)
    // Goes on until it has faded.
    Timer {
        id: rest
        interval: 9000
        onTriggered: {
            root.alive = false;
            root.last = Qt.point(-1, -1);
        }
    }
    Connections {
        target: Stage
        function onPointed() {
            if (Stage.output !== root.screen?.name)
                return;
            root.alive = true;
            rest.restart();
        }
        enabled: root.visible
    }
    function step(by) {
        if (!alive)
            return;
        const here = Stage.output === screen?.name ? Qt.point(Stage.at.x / Stage.unit, Stage.at.y / Stage.unit) : last;
        next.was = last.x < 0 ? here : last;
        next.now = here;
        next.by = by;
        next.time = Stage.time;
        last = here;
        held.scheduleUpdate();
    }
    ShaderEffect {
        id: next
        width: 240
        height: Math.max(1, Math.round(240 * root.height / Math.max(1, root.width)))
        blending: false
        property size res: root.span
        property point now: Qt.point(0, 0)
        property point was: Qt.point(0, 0)
        property real by: 0
        property real time: 0
        property var last: held
        fragmentShader: Qt.resolvedUrl("shaders/wake.frag.qsb")
    }
    ShaderEffectSource {
        id: held
        sourceItem: next
        hideSource: true
        visible: false
        live: false
        recursive: true
        smooth: true
        format: ShaderEffectSource.RGBA16F
        textureSize: Qt.size(next.width, next.height)
    }
}
