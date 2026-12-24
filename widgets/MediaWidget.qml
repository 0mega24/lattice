import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.components
import qs.config
import qs.services
import qs.theme

// The song, as a line of the date above it: bars that move with it, its name and who plays it. With its cover if Config.songCover.
RowLayout {
    id: root

    property bool live: false
    readonly property bool ready: Media.active !== null && Media.title !== ""
    readonly property real k: Config.textScale

    spacing: Math.round(12 * k)

    Uses {
        on: root.live && Config.songBars && Media.playing
        count: (by) => {
            return Audio.meterUsers += by;
        }
    }

    ClippingRectangle {
        visible: Config.songCover && Media.art !== ""
        implicitWidth: Math.round(52 * root.k)
        implicitHeight: implicitWidth
        radius: Theme.radiusRow
        color: Colors.alpha(Colors.wallInk, 0.12)

        Image {
            anchors.fill: parent
            source: Config.songCover ? Media.art : ""
            sourceSize: Qt.size(128, 128)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

    }

    MusicBars {
        visible: Config.songBars && Audio.here
        live: visible && root.live
        Layout.preferredHeight: Math.round(30 * root.k)
        count: 9
        thick: Math.round(4 * root.k)
        spacing: 3
        color: Colors.wallInk
    }

    ColumnLayout {
        spacing: 2

        Words {
            Layout.maximumWidth: 360 * root.k
            bold: true
            text: Media.title
        }

        Words {
            Layout.maximumWidth: 360 * root.k
            visible: text !== ""
            text: Media.artist
            color: Colors.wallDim
        }

    }

}
