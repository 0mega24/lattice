pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.theme

// The ring of the lock (lock/LockRing.qml, which is a program of its own): each letter lights an arc somewhere on it, so it does not
// show how many there are. It turns while the answer is looked at, and is red when that was wrong.
Item {
    id: root
    property bool typed: false
    property bool busy: false
    property real thickness: 6
    property color ground: "transparent"
    readonly property real radius: width / 2 - thickness / 2 - 1
    implicitWidth: 142
    implicitHeight: 142

    property int next: 0
    function hit(back) {
        const arc = arcs.itemAt(next);
        next = (next + 1) % arcs.count;
        if (!arc)
            return;
        arc.from = Math.random() * 360;
        arc.color = back ? Colors.redOnDark : Colors.accent;
        arc.flash.restart();
    }
    function fail() {
        wrong.flash.restart();
    }

    component Arc: Shape {
        id: arc
        property real from: 0
        property real sweep: 360
        property color color
        property int stay: 120
        property alias flash: flash
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 8
        ShapePath {
            fillColor: "transparent"
            strokeColor: arc.color
            strokeWidth: root.thickness
            capStyle: arc.sweep < 360 ? ShapePath.RoundCap : ShapePath.FlatCap
            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.radius
                radiusY: root.radius
                startAngle: arc.from
                sweepAngle: arc.sweep
            }
        }
        SequentialAnimation {
            id: flash
            PropertyAction {
                target: arc
                property: "opacity"
                value: 1
            }
            PauseAnimation {
                duration: arc.stay
            }
            NumberAnimation {
                target: arc
                property: "opacity"
                to: 0
                duration: Motion.slow1
            }
        }
    }

    // The face, inside the ring.
    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 8
        ShapePath {
            fillColor: root.ground
            strokeColor: "transparent"
            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: root.radius - root.thickness * 2.2
                radiusY: radiusX
                startAngle: 0
                sweepAngle: 360
            }
        }
    }
    Arc {
        color: root.typed ? Colors.alpha(Colors.accent, 0.4) : Qt.rgba(1, 1, 1, 0.24)
        Behavior on color {
            ColorAnimation {
                duration: Motion.moderate2
            }
        }
    }
    Repeater {
        id: arcs
        model: 6
        Arc {
            required property int index
            sweep: 46
            opacity: 0
        }
    }
    Arc {
        sweep: 290
        color: Colors.accent
        opacity: root.busy ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.moderate2
            }
        }
        RotationAnimation on rotation {
            running: root.busy
            from: 0
            to: 360
            duration: Motion.slow2 * 1.5
            loops: Animation.Infinite
        }
    }
    Arc {
        id: wrong
        color: Colors.redOnDark
        opacity: 0
        stay: 450
    }
}
