import QtQuick
import qs.services

// Smoke that the pointer leaves: the air as one small picture, the smoke in it as a larger one, each made from the one before by a step.
// It stays a few seconds after the pointer has stopped.
Item {
    id: root
    property var screen
    readonly property size span: Qt.size(width / Stage.unit, height / Stage.unit)
    property bool alive: false
    readonly property alias picture: ink
    property point last: Qt.point(-1, -1)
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
        enabled: root.visible
        function onPointed() {
            if (Stage.output !== root.screen?.name)
                return;
            root.alive = true;
            rest.restart();
        }
    }
    function step(by) {
        if (!alive)
            return;
        const here = Stage.output === screen?.name ? Qt.point(Stage.at.x / Stage.unit, Stage.at.y / Stage.unit) : last;
        for (const next of [nextAir, nextInk]) {
            next.was = last.x < 0 ? here : last;
            next.now = here;
            next.by = by;
            next.time = Stage.time % 600;
        }
        last = here;
        air.scheduleUpdate();
        ink.scheduleUpdate();
    }
    component Next: ShaderEffect {
        height: Math.max(1, Math.round(width * root.height / Math.max(1, root.width)))
        blending: false
        property size res: root.span
        property point now: Qt.point(0, 0)
        property point was: Qt.point(0, 0)
        property real by: 0
        property real time: 0
        property size cell: Qt.size(root.span.width / nextAir.width, root.span.height / nextAir.height)
    }
    component Held: ShaderEffectSource {
        hideSource: true
        visible: false
        live: false
        recursive: true
        smooth: true
        format: ShaderEffectSource.RGBA16F
        textureSize: Qt.size(sourceItem.width, sourceItem.height)
    }
    Next {
        id: nextAir
        width: 256
        property var last: air
        property var ink: ink
        fragmentShader: Qt.resolvedUrl("shaders/air.frag.qsb")
    }
    Next {
        id: nextInk
        width: 1152
        property var last: ink
        property var air: air
        property size dot1: Qt.size(root.span.width / width, root.span.height / height)
        fragmentShader: Qt.resolvedUrl("shaders/ink.frag.qsb")
    }
    Held {
        id: air
        sourceItem: nextAir
    }
    Held {
        id: ink
        sourceItem: nextInk
    }
}
