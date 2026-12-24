import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.config
import qs.theme
import qs.services
import qs.components

// The song: its cover, its name and who plays it.
RowLayout {
    readonly property bool ready: Media.active !== null && Media.title !== ""
    spacing: 14
    ClippingRectangle {
        implicitWidth: 64
        implicitHeight: 64
        radius: Theme.radiusRow
        color: Colors.alpha(Colors.wallInk, 0.12)
        Image {
            anchors.fill: parent
            source: Media.art
            sourceSize: Qt.size(128, 128)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Icon {
            anchors.centerIn: parent
            visible: Media.art === ""
            name: "music"
            size: 24
            color: Colors.wallInk
        }
    }
    ColumnLayout {
        spacing: 2
        Words {
            Layout.maximumWidth: 320 * Config.textScale
            bold: true
            text: Media.title
        }
        Words {
            Layout.maximumWidth: 320 * Config.textScale
            visible: text !== ""
            text: Media.artist
            color: Colors.wallDim
        }
    }
}
