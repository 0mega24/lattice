import QtQuick
import QtQuick.Shapes
import qs.config
import qs.theme
import qs.services

// Scrolling line graph of the last `capacity` samples. New samples slide in
// from the right over one sample interval instead of jumping, and the
// vertical scale is fixed at `max` (it only grows if a sample exceeds it),
// so the line never rescales between updates.
Item {
    id: root
    property var values: []
    property real max: 100
    property int capacity: 30
    property int interval: 2000          // sampling period, for the scroll
    property color color: Colors.accent
    property real stroke: 2
    property bool filled: true // the area below the line
    // The ground below the line in one tone, not one that fades down.
    property bool even: false
    property real scaleMax: max
    readonly property real step: width / Math.max(1, capacity - 2)
    property real offset: 0
    clip: true

    onValuesChanged: {
        const peak = Math.max(...values, 0);
        if (peak > scaleMax)
            scaleMax = Math.ceil(peak * 1.1);
        // Start one step to the right and glide into place. The glide runs
        // for the whole sample period, so skip it while hidden (e.g. on
        // another dashboard tab) instead of animating unseen every frame.
        scroll.stop();
        if (!visible) {
            offset = 0;
            return;
        }
        offset = step;
        scroll.start();
    }
    NumberAnimation {
        id: scroll
        target: root
        property: "offset"
        to: 0
        duration: root.interval
    }

    function valueY(v) {
        return height - 2 - (height - 4) * Math.min(1, v / scaleMax);
    }
    // Newest sample sits at the right edge (plus the scroll offset).
    readonly property string line: {
        const v = values, n = v.length;
        if (n < 2)
            return "";
        const right = width;
        let p = "";
        for (let i = 0; i < n; i++) {
            const x = right - (n - 1 - i) * step;
            p += (i === 0 ? "M " : " L ") + x + " " + valueY(v[i]);
        }
        return p;
    }
    readonly property real firstX: width - (values.length - 1) * step

    Shape {
        // Scroll the existing geometry; only rebuild paths for new samples.
        x: root.offset
        width: root.width
        height: root.height
        preferredRendererType: Shape.CurveRenderer
        visible: root.values.length > 1
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                y1: 0
                y2: root.height
                GradientStop {
                    position: 0
                    color: Colors.alpha(root.color, !root.filled ? 0 : root.even ? 0.17 : 0.35)
                }
                GradientStop {
                    position: 1
                    color: Colors.alpha(root.color, root.even ? 0.17 : 0)
                }
            }
            PathSvg {
                path: root.line ? `M ${root.firstX} ${root.height} L ${root.line.slice(2)} L ${root.width} ${root.height} Z` : ""
            }
        }
        ShapePath {
            strokeColor: root.color
            strokeWidth: root.stroke
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            PathSvg {
                path: root.line
            }
        }
    }
}
