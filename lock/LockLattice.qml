pragma ComponentBehavior: Bound
import QtQuick

// The shell's 24 px lattice grid behind the lock, even over the whole screen,
// under a vignette that darkens the edges. It stays alive: cells light and
// fade on their own, pulse() lights one on each key, and a wrong password
// scatters a few red ones.
Item {
    id: root
    readonly property int cell: 24
    readonly property color line: LockTheme.foreground
    readonly property color accent: LockTheme.accent
    readonly property int cols: Math.ceil(width / cell)
    readonly property int rows: Math.ceil(height / cell)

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
    // Cells at random places: one quiet one per key, a few red ones for a wrong password.
    function pulse(failed) {
        const count = failed ? 12 : 1;
        for (let i = 0; i < count; i++)
            light(Math.floor(Math.random() * cols), Math.floor(Math.random() * rows), failed ? LockTheme.red : accent, failed ? 0.28 : 0.14, failed ? Math.random() * 300 : 0);
    }

    onLineChanged: grid.requestPaint()
    onWidthChanged: grid.requestPaint()
    onHeightChanged: grid.requestPaint()

    Canvas {
        id: grid
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.lineWidth = 1;
            const l = root.line;
            // Lines in short runs, so each run fades with its distance to the middle.
            for (let col = 0; col <= root.cols; col++)
                for (let row = 0; row < root.rows; row++) {
                    const x = col * root.cell + 0.5, y = row * root.cell;
                    ctx.strokeStyle = Qt.rgba(l.r, l.g, l.b, 0.05);
                    ctx.beginPath();
                    ctx.moveTo(x, y);
                    ctx.lineTo(x, y + root.cell);
                    ctx.stroke();
                }
            for (let row = 0; row <= root.rows; row++)
                for (let col = 0; col < root.cols; col++) {
                    const x = col * root.cell, y = row * root.cell + 0.5;
                    ctx.strokeStyle = Qt.rgba(l.r, l.g, l.b, 0.05);
                    ctx.beginPath();
                    ctx.moveTo(x, y);
                    ctx.lineTo(x + root.cell, y);
                    ctx.stroke();
                }
            // A brighter cross every fourth crossing: the grid's major marks.
            for (let col = 0; col <= root.cols; col += 4)
                for (let row = 0; row <= root.rows; row += 4) {
                    const x = col * root.cell + 0.5, y = row * root.cell + 0.5;
                    ctx.strokeStyle = Qt.rgba(l.r, l.g, l.b, 0.1);
                    ctx.beginPath();
                    ctx.moveTo(x - 3, y);
                    ctx.lineTo(x + 4, y);
                    ctx.moveTo(x, y - 3);
                    ctx.lineTo(x, y + 4);
                    ctx.stroke();
                }
        }
    }

    // Ambient life: now and then a cell lights and fades.
    Timer {
        running: root.visible && root.opacity > 0
        repeat: true
        interval: 1600
        onTriggered: root.light(Math.floor(Math.random() * root.cols), Math.floor(Math.random() * root.rows), root.accent, 0.06 + 0.06 * Math.random(), 0)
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

    // The vignette: the edges darken in straight bands; the corners, where two
    // bands meet, darkest.
    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: parent.height * 0.3
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(0, 0, 0, 0.4)
            }
            GradientStop {
                position: 1
                color: "transparent"
            }
        }
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: parent.height * 0.3
        gradient: Gradient {
            GradientStop {
                position: 0
                color: "transparent"
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, 0.45)
            }
        }
    }
    Rectangle {
        anchors.left: parent.left
        width: parent.width * 0.22
        height: parent.height
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: Qt.rgba(0, 0, 0, 0.35)
            }
            GradientStop {
                position: 1
                color: "transparent"
            }
        }
    }
    Rectangle {
        anchors.right: parent.right
        width: parent.width * 0.22
        height: parent.height
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: "transparent"
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, 0.35)
            }
        }
    }
}
