pragma ComponentBehavior: Bound
import QtQuick

// A faint honeycomb vignette in the screen corners, with a few tinted cells.
// flash() sometimes lights up a corner cell, echoing the ring.
Item {
    id: root
    property real cell: 34
    readonly property real stepX: Math.sqrt(3) * cell
    readonly property real stepY: 1.5 * cell
    readonly property color line: LockTheme.foreground
    readonly property color tint: LockTheme.accent

    function center(col, row) {
        return [col * stepX + (row % 2 ? stepX / 2 : 0), row * stepY];
    }
    // 1 at a screen corner, fading to 0 toward the middle. Distances are
    // relative to the screen size so the corners cover about a third of it.
    function edgeness(x, y) {
        const d = Math.hypot(Math.min(x, width - x) / width, Math.min(y, height - y) / height);
        const t = Math.max(0, Math.min(1, 1 - d / 0.42));
        return t * t * (3 - 2 * t);
    }
    // Stable pseudo-random value per cell so repaints look the same.
    function hash(col, row) {
        const s = Math.sin(col * 127.1 + row * 311.7) * 43758.5453;
        return s - Math.floor(s);
    }

    property int next: 0
    function flash() {
        const seg = pool.itemAt(next);
        next = (next + 1) % pool.count;
        if (!seg || width <= 0 || Math.random() > 0.45)
            return;
        // Prefer cells where the grid is visible.
        for (let tries = 0; tries < 40; tries++) {
            const col = Math.floor(Math.random() * (width / stepX + 1)), row = Math.floor(Math.random() * (height / stepY + 1));
            const c = center(col, row);
            if (edgeness(c[0], c[1]) > 0.4) {
                seg.x = c[0] - seg.width / 2;
                seg.y = c[1] - seg.height / 2;
                seg.peak = 0.4 + 0.6 * edgeness(c[0], c[1]);
                seg.flash.restart();
                return;
            }
        }
    }

    onLineChanged: grid.requestPaint()
    onTintChanged: grid.requestPaint()
    onWidthChanged: grid.requestPaint()
    onHeightChanged: grid.requestPaint()

    Canvas {
        id: grid
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            // Cells have barely rounded corners.
            const r = root.cell * 0.94, f = 0.1;
            const cols = Math.ceil(width / root.stepX) + 1, rows = Math.ceil(height / root.stepY) + 1;
            ctx.lineWidth = 1;
            ctx.lineJoin = "round";
            for (let row = 0; row <= rows; row++)
                for (let col = -1; col <= cols; col++) {
                    const c = root.center(col, row), e = root.edgeness(c[0], c[1]);
                    if (e <= 0.01)
                        continue;
                    const pts = [];
                    for (let k = 0; k < 6; k++) {
                        const a = Math.PI / 3 * k + Math.PI / 6;
                        pts.push([c[0] + r * Math.cos(a), c[1] + r * Math.sin(a)]);
                    }
                    ctx.beginPath();
                    for (let k = 0; k < 6; k++) {
                        const p = pts[k], a = pts[(k + 5) % 6], b = pts[(k + 1) % 6];
                        const x1 = p[0] + (a[0] - p[0]) * f, y1 = p[1] + (a[1] - p[1]) * f;
                        k === 0 ? ctx.moveTo(x1, y1) : ctx.lineTo(x1, y1);
                        ctx.quadraticCurveTo(p[0], p[1], p[0] + (b[0] - p[0]) * f, p[1] + (b[1] - p[1]) * f);
                    }
                    ctx.closePath();
                    const h = root.hash(col, row);
                    if (h > 0.95) {
                        ctx.fillStyle = Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.025 + 0.045 * e);
                        ctx.fill();
                    }
                    ctx.strokeStyle = Qt.rgba(root.line.r, root.line.g, root.line.b, 0.08 * e);
                    ctx.stroke();
                }
        }
    }

    Repeater {
        id: pool
        model: 4
        LockHex {
            id: seg
            required property int index
            property alias flash: flashAnim
            property real peak: 1
            width: root.stepX * 0.94
            height: root.cell * 2 * 0.94
            vertical: true
            cornerRadius: root.cell * 0.1
            color: Qt.rgba(LockTheme.accent.r, LockTheme.accent.g, LockTheme.accent.b, 0.08)
            strokeColor: Qt.rgba(LockTheme.accent.r, LockTheme.accent.g, LockTheme.accent.b, 0.25)
            strokeWidth: 1
            opacity: 0
            SequentialAnimation {
                id: flashAnim
                NumberAnimation {
                    target: seg
                    property: "opacity"
                    to: seg.peak
                    duration: 90
                }
                NumberAnimation {
                    target: seg
                    property: "opacity"
                    to: 0
                    duration: 900
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
