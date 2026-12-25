import QtQuick
import QtQuick.Shapes
import qs.config
import qs.theme
import qs.services
import qs.components

// One landscape of the load graph: readings from 0 to 100, the newest on the right, behind the layer of the picture that `by` is the map of.
Item {
    id: root
    property var values: []
    property string by: ""
    property bool behind: true
    // Its line is behind the picture too, not only its area.
    property bool sunk: false
    property string words: ""
    property color tone: Colors.accent
    property var screen
    // How high the 0 % line is, and which part of the whole graph this screen shows, as parts of the screen.
    property real base: Config.loadBase
    property real from: 0
    property real span: 1
    readonly property int count: values.length
    readonly property real step: width * span / Math.max(1, count - 1)
    readonly property real zero: height - Math.min(height, (screen?.height ?? 1) * base)
    readonly property bool bars: Config.loadShape === "bars"
    function high(i) {
        const edge = Config.loadStroke + 1;
        return zero - edge - (zero - 2 * edge) * Math.min(1, values[i] / 100);
    }
    // Rounded: the curve goes through the middle of each two readings. It goes on one step to the right, for the slide.
    readonly property string line: {
        if (count < 2 || bars)
            return "";
        const x = i => i * step;
        let p = `${x(0)} ${high(0)}`;
        for (let i = 1; i < count - 1; i++)
            p += ` Q ${x(i)} ${high(i)} ${(x(i) + x(i + 1)) / 2} ${(high(i) + high(i + 1)) / 2}`;
        return p + ` L ${x(count - 1)} ${high(count - 1)}`;
    }
    readonly property string body: {
        if (count < 2)
            return "";
        if (!bars)
            return `M 0 ${height} L ${line} L ${step * count} ${high(count - 1)} L ${step * count} ${height} Z`;
        // Slanted at the top as the pieces of the bar.
        const gap = Math.min(step * 0.3, Config.pieceGap), lean = Math.min(step * 0.35, 10);
        let p = "";
        for (let i = 0; i < count; i++) {
            const x = i * step + gap / 2, to = (i + 1) * step - gap / 2, y = Math.min(zero - 3, high(i));
            p += `M ${x} ${height} L ${x} ${y + lean} L ${to} ${y} L ${to} ${height} Z `;
        }
        return p;
    }

    // A new reading comes in from the right.
    property real slid: 0
    // Under a window or the lock nobody sees it.
    onValuesChanged: if (Config.loadGlide && Stage.rate > 0 && visible && !Shale.away && !Shale.session.locked && !Shale.coveredOn(screen?.name ?? ""))
        slide.restart()
    NumberAnimation {
        id: slide
        target: root
        property: "slid"
        from: root.step
        to: 0
        duration: Motion.slow2
        easing.type: Easing.OutCubic
    }

    component Line: Shape {
        width: root.width
        height: root.height
        x: root.slid - root.from * root.width + Stage.lean.x * Stage.weight(root.behind ? "far" : "")
        visible: Config.loadStroke > 0 && root.line !== ""
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.tone
            strokeWidth: Config.loadStroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg {
                path: root.line ? "M " + root.line : ""
            }
        }
    }
    Item {
        id: all
        anchors.fill: parent
        clip: true
        Shape {
            width: parent.width
            height: parent.height
            x: root.slid - root.from * root.width + Stage.lean.x * Stage.weight(root.behind ? "far" : "")
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    y1: 0
                    // One of three ends at its own ground, or the one behind it would be lost under it.
                    y2: root.sunk ? Math.min(root.height, root.zero + root.height * 0.12) : root.height
                    GradientStop {
                        position: 0
                        color: Colors.alpha(root.tone, Config.loadOpacity)
                    }
                    GradientStop {
                        position: 1
                        color: Colors.alpha(root.tone, 0)
                    }
                }
                PathSvg {
                    path: root.body
                }
            }
        }
        Loader {
            active: root.sunk
            sourceComponent: Line {}
        }
    }
    ShaderEffectSource {
        id: flat
        sourceItem: cut.on ? all : null
        hideSource: cut.ready
        visible: false
    }
    Behind {
        id: cut
        anchors.fill: parent
        on: root.behind && root.by !== ""
        by: root.by
        source: flat
        screen: root.screen
        readonly property real share: root.height / Math.max(1, root.screen?.height ?? 1)
        place: Qt.vector4d(0, 1 - share, 1, share)
    }
    Loader {
        active: !root.sunk
        sourceComponent: Line {}
    }
    // Its name, over the start of its line.
    Label {
        visible: text !== "" && root.count > 1 && root.from === 0
        text: root.words
        x: 16 + Stage.lean.x * Stage.weight("far")
        y: Math.max(0, Math.min(root.high(0), root.high(Math.min(2, Math.max(0, root.count - 1)))) - height - 4)
        font.pixelSize: Math.round(12 * Config.textScale)
        color: Colors.alpha(Colors.wallInk, 0.7)
    }
}
