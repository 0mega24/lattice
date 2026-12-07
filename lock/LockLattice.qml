pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// The shell's 24 px lattice grid behind the lock, strongest toward the edges.
// It stays alive: cells light and fade on their own, a light sweep crosses
// the grid now and then, and pulse() sends a wave of cells out from a point
// (the ring) on each key, in red when the password was wrong.
Item {
    id: root
    readonly property int cell: 24
    readonly property color line: LockTheme.foreground
    readonly property color accent: LockTheme.accent
    readonly property int cols: Math.ceil(width / cell)
    readonly property int rows: Math.ceil(height / cell)

    // 1 at the screen edges, 0 in the calm middle where the clock and ring sit.
    function edgeness(x, y) {
        const d = Math.hypot((x - width / 2) / width, (y - height / 2) / height);
        const t = Math.max(0, Math.min(1, (d - 0.24) / 0.38));
        return t * t * (3 - 2 * t);
    }

    property int next: 0
    function light(col, row, color, peak, delay) {
        const c = pool.itemAt(next);
        next = (next + 1) % pool.count;
        if (!c)
            return;
        c.x = col * cell + 2;
        c.y = row * cell + 2;
        c.color = color;
        c.peak = peak;
        c.delay = delay;
        c.anim.restart();
    }
    // A ring of cells around `origin`, lit from the inside out.
    function pulse(origin, failed) {
        const count = failed ? 26 : 9;
        const color = failed ? LockTheme.red : accent;
        for (let i = 0; i < count; i++) {
            const a = Math.random() * Math.PI * 2, r = 110 + Math.random() * (failed ? 420 : 260);
            const col = Math.floor((origin.x + Math.cos(a) * r) / cell), row = Math.floor((origin.y + Math.sin(a) * r) / cell);
            light(col, row, color, 0.22 + 0.2 * Math.random(), (r - 110) * 1.1);
        }
    }

    onLineChanged: grid.requestPaint()
    onWidthChanged: grid.requestPaint()
    onHeightChanged: grid.requestPaint()

    Canvas {
        id: grid
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        layer.enabled: true
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.lineWidth = 1;
            const l = root.line;
            // Lines in short runs, so each run fades with its distance to the middle.
            for (let col = 0; col <= root.cols; col++)
                for (let row = 0; row < root.rows; row++) {
                    const x = col * root.cell + 0.5, y = row * root.cell;
                    ctx.strokeStyle = Qt.rgba(l.r, l.g, l.b, 0.05 * root.edgeness(x, y + root.cell / 2));
                    ctx.beginPath();
                    ctx.moveTo(x, y);
                    ctx.lineTo(x, y + root.cell);
                    ctx.stroke();
                }
            for (let row = 0; row <= root.rows; row++)
                for (let col = 0; col < root.cols; col++) {
                    const x = col * root.cell, y = row * root.cell + 0.5;
                    ctx.strokeStyle = Qt.rgba(l.r, l.g, l.b, 0.05 * root.edgeness(x + root.cell / 2, y));
                    ctx.beginPath();
                    ctx.moveTo(x, y);
                    ctx.lineTo(x + root.cell, y);
                    ctx.stroke();
                }
            // A brighter cross every fourth crossing: the grid's major marks.
            for (let col = 0; col <= root.cols; col += 4)
                for (let row = 0; row <= root.rows; row += 4) {
                    const x = col * root.cell + 0.5, y = row * root.cell + 0.5, e = root.edgeness(x, y);
                    if (e < 0.05)
                        continue;
                    ctx.strokeStyle = Qt.rgba(l.r, l.g, l.b, 0.2 * e);
                    ctx.beginPath();
                    ctx.moveTo(x - 3, y);
                    ctx.lineTo(x + 4, y);
                    ctx.moveTo(x, y - 3);
                    ctx.lineTo(x, y + 4);
                    ctx.stroke();
                }
        }
    }

    // The sweep: an accent band that only shows where the grid lines are.
    Item {
        id: sweepSource
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle {
            id: band
            width: root.width * 0.35
            height: root.height * 2.2
            y: -root.height * 0.6
            rotation: 24
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: "transparent"
                }
                GradientStop {
                    position: 0.5
                    color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45)
                }
                GradientStop {
                    position: 1
                    color: "transparent"
                }
            }
            SequentialAnimation on x {
                loops: Animation.Infinite
                NumberAnimation {
                    from: -root.width * 0.6
                    to: root.width * 1.25
                    duration: 6000
                    easing.type: Easing.InOutSine
                }
                PauseAnimation {
                    duration: 9000
                }
            }
        }
    }
    MultiEffect {
        anchors.fill: parent
        source: sweepSource
        maskEnabled: true
        maskSource: grid
        maskThresholdMin: 0.0
        maskSpreadAtMin: 0.0
    }

    // Ambient life: now and then a cell near the edge lights and fades.
    Timer {
        running: root.visible && root.opacity > 0
        repeat: true
        interval: 650
        onTriggered: {
            for (let tries = 0; tries < 20; tries++) {
                const col = Math.floor(Math.random() * root.cols), row = Math.floor(Math.random() * root.rows);
                const e = root.edgeness((col + 0.5) * root.cell, (row + 0.5) * root.cell);
                if (e > 0.35) {
                    root.light(col, row, root.accent, 0.06 + 0.14 * e, 0);
                    return;
                }
            }
        }
    }

    Repeater {
        id: pool
        model: 40
        Rectangle {
            id: lit
            required property int index
            property alias anim: anim
            property real peak: 0.2
            property int delay: 0
            width: root.cell - 4
            height: root.cell - 4
            // Concentric with the grid cell it sits in at a 2 px inset.
            radius: 2
            opacity: 0
            SequentialAnimation {
                id: anim
                PauseAnimation {
                    duration: lit.delay
                }
                NumberAnimation {
                    target: lit
                    property: "opacity"
                    to: lit.peak
                    duration: 260
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: lit
                    property: "opacity"
                    to: 0
                    duration: 1800
                    easing.type: Easing.InOutSine
                }
            }
        }
    }
}
