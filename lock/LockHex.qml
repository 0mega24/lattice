import QtQuick
import QtQuick.Shapes

// A hexagon with softened corners. Flat top by default, with points left and
// right; it stretches into a hex pill when wider than a regular hexagon.
// `vertical` turns it pointy-top for honeycomb tiles and the avatar.
Shape {
    id: root
    property color color: "transparent"
    property color strokeColor: "transparent"
    property real strokeWidth: 0
    property real cornerRadius: 4
    property bool vertical: false
    preferredRendererType: Shape.CurveRenderer

    // Corner points inside the box, inset so the stroke stays within bounds.
    function corners(w, h, vertical, inset) {
        if (vertical) {
            const pts = corners(h, w, false, inset);
            return pts.map(p => [p[1], p[0]]);
        }
        const x0 = inset, y0 = inset, x1 = w - inset, y1 = h - inset;
        const point = Math.min((x1 - x0) / 2, (y1 - y0) * 0.2887);
        return [[x0 + point, y0], [x1 - point, y0], [x1, (y0 + y1) / 2], [x1 - point, y1], [x0 + point, y1], [x0, (y0 + y1) / 2]];
    }
    function svg(pts, r) {
        let d = "";
        const n = pts.length;
        for (let k = 0; k < n; k++) {
            const p = pts[k], a = pts[(k + n - 1) % n], b = pts[(k + 1) % n];
            const la = Math.hypot(a[0] - p[0], a[1] - p[1]), lb = Math.hypot(b[0] - p[0], b[1] - p[1]);
            const c = Math.min(r, la / 2, lb / 2);
            const p1 = [p[0] + (a[0] - p[0]) * c / la, p[1] + (a[1] - p[1]) * c / la];
            const p2 = [p[0] + (b[0] - p[0]) * c / lb, p[1] + (b[1] - p[1]) * c / lb];
            d += `${k === 0 ? "M" : "L"} ${p1[0]} ${p1[1]} Q ${p[0]} ${p[1]} ${p2[0]} ${p2[1]} `;
        }
        return d + "Z";
    }

    ShapePath {
        fillColor: root.color
        strokeColor: root.strokeWidth > 0 ? root.strokeColor : "transparent"
        strokeWidth: root.strokeWidth > 0 ? root.strokeWidth : -1
        joinStyle: ShapePath.RoundJoin
        PathSvg {
            path: root.width > 0 && root.height > 0 ? root.svg(root.corners(root.width, root.height, root.vertical, root.strokeWidth / 2), root.cornerRadius) : ""
        }
    }
}
