import QtQuick
import QtQuick.Shapes
import qs.config
import qs.theme
import qs.services
import qs.components

// An account of the authenticator with its code; the ring is the time the code has left.
RibbonRow {
    id: row
    required property var modelData
    required property int index
    property bool copied: false
    signal edited
    readonly property var code: Authix.codeFor(modelData.name)
    readonly property bool hotp: modelData.type === "hotp"
    readonly property real frac: code?.period ? Math.max(0, Math.min(1, code.remaining / code.period)) : 0
    // 0 to 1 over the last 8 seconds of a code.
    readonly property real urgency: !hotp && code && code.remaining !== null ? Math.max(0, Math.min(1, (8 - code.remaining) / 7)) : 0
    readonly property color redder: Colors.alpha(Colors.red, urgency)
    key: index < 9 ? String(index + 1) : ""
    icon: hotp ? "rotate" : ""
    words: modelData.issuer || modelData.name
    about: [modelData.account, ...(modelData.tags ?? []).map(t => "#" + t)].filter(x => x).join("  ")
    spare: figure.width + 66
    onUsed: Authix.copy(modelData.name)

    Shape {
        visible: !row.hotp && !(ShellState.altHeld && row.key !== "")
        x: 15
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 18
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Colors.alpha(Colors.glassInk, 0.16)
            strokeWidth: 2.5
            fillColor: "transparent"
            PathAngleArc {
                centerX: 9
                centerY: 9
                radiusX: 7
                radiusY: 7
                sweepAngle: 360
            }
        }
        ShapePath {
            strokeColor: Qt.tint(Colors.glassBright, row.redder)
            strokeWidth: 2.5
            capStyle: ShapePath.FlatCap
            fillColor: "transparent"
            PathAngleArc {
                centerX: 9
                centerY: 9
                radiusX: 7
                radiusY: 7
                startAngle: -90
                sweepAngle: 360 * ring.value
            }
        }
        // Smooth between the ticks; at once when a new code starts.
        QtObject {
            id: ring
            property real value: row.frac
            Behavior on value {
                enabled: ring.value > 1.5 / Math.max(1, row.code?.period ?? 30)
                NumberAnimation {
                    duration: Motion.slow2
                }
            }
        }
    }
    Label {
        id: figure
        anchors.right: parent.right
        anchors.rightMargin: 44
        height: parent.height
        text: row.copied ? Tr.t("state.copied") : row.code ? Authix.group(row.code.code) : row.hotp ? Tr.t("codes.generate") : ""
        use: "code"
        weight: Font.DemiBold
        font.pixelSize: row.panel?.letters ?? 15
        color: row.copied ? Colors.glassBright : row.code ? Qt.tint(Colors.glassInk, row.redder) : Colors.glassDim
        Behavior on color {
            ColorAnimation {
                duration: Motion.slow2
            }
        }
    }
    Icon {
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        name: "settings"
        size: 16
        color: tool.containsMouse ? Colors.glassInk : Colors.glassFaint
        MouseArea {
            id: tool
            anchors.fill: parent
            anchors.margins: -10
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.edited()
        }
    }
}
