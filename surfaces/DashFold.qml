import QtQuick
import qs.config
import qs.theme
import qs.components

// A folded piece: what it is about, its one large line, and what is in it below that.
Column {
    id: root
    property string name
    property string large
    readonly property real k: Config.textScale
    // What is left for the content below the large line.
    readonly property real room: height - 66 * k
    anchors.fill: parent
    Upright {
        height: Math.round(28 * root.k)
        DashText {
            width: parent.width
            height: parent.height
            verticalAlignment: Text.AlignBottom
            text: root.name
        }
    }
    Upright {
        height: Math.round(38 * root.k)
        DashText {
            width: parent.width
            height: parent.height
            text: root.large
            weight: Font.Bold
            font.pixelSize: Math.round(28 * root.k)
            // A long figure ("671 GB") gets smaller, never cut.
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Math.round(16 * root.k)
        }
    }
}
