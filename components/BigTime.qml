import QtQuick

// The time in the font of the clock. Its colon takes no more room than it needs: in a font with one width for all characters it would
// stand in a gap as wide as a digit. The desktop, the lock and the measures of both (`wide`) use this one, so they lie on each other.
Item {
    id: root
    property string text: "00:00"
    // As faces.clock of config/fonts.js.
    property var face
    property real pixels: 100
    // Between the characters, as a part of the font size.
    property real spacing: 0
    property color ink: "white"
    property color accent: ink
    readonly property var parts: text.split(":")
    // The air that a digit has on both of its sides, and the colon too.
    readonly property real cell: Math.min(colon.advanceWidth, colon.tightBoundingRect.width + digit.advanceWidth - digit.tightBoundingRect.width)
    // The height of a digit and the width of the time.
    readonly property real cap: digit.tightBoundingRect.height
    readonly property real wide: hours.implicitWidth + cell + pixels * spacing + minutes.implicitWidth
    readonly property font font: ({
            family: face.family,
            weight: face.weight,
            variableAxes: face.axes,
            features: face.features,
            pixelSize: pixels
        })
    implicitWidth: wide
    implicitHeight: hours.implicitHeight
    component Part: Text {
        height: root.height
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        // Smooth at any size: the others cut large round digits into straight lines.
        renderType: Text.CurveRendering
        color: root.ink
        font.family: root.font.family
        font.weight: root.font.weight
        font.variableAxes: root.font.variableAxes
        font.features: root.font.features
        font.pixelSize: root.font.pixelSize
        font.letterSpacing: root.pixels * root.spacing
    }
    TextMetrics {
        id: digit
        font: root.font
        text: "0"
    }
    TextMetrics {
        id: colon
        font: root.font
        text: ":"
    }
    Part {
        id: hours
        x: (root.width - root.wide) / 2
        text: root.parts[0]
    }
    Part {
        x: hours.x + hours.implicitWidth + (root.cell - colon.tightBoundingRect.width) / 2 - colon.tightBoundingRect.x
        text: ":"
        color: root.accent
    }
    Part {
        id: minutes
        x: hours.x + root.wide - implicitWidth
        text: root.parts[1] ?? ""
    }
}
