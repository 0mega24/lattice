pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.config
import qs.theme
import qs.services
import qs.components

// The song: its cover, its name, and the live level hanging under it.
RowLayout {
    id: root
    property bool live: false
    readonly property bool ready: Media.active !== null && Media.title !== ""
    readonly property bool metered: live && Media.playing
    spacing: 14
    Uses {
        on: root.metered
        count: by => Audio.meterUsers += by
    }
    ClippingRectangle {
        implicitWidth: 76
        implicitHeight: 76
        radius: Theme.inner(Theme.radiusPanel, 14)
        color: Colors.layer2
        Image {
            anchors.fill: parent
            source: Media.art
            sourceSize: Qt.size(152, 152)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Icon {
            anchors.centerIn: parent
            visible: Media.art === ""
            name: "music"
            size: 24
            color: Colors.dim
        }
    }
    ColumnLayout {
        spacing: 2
        Label {
            Layout.preferredWidth: 202 * Config.textScale
            text: Media.title || "Nothing playing"
            font.pixelSize: Theme.textLarge
            font.weight: Font.DemiBold
        }
        Label {
            Layout.fillWidth: true
            text: Media.artist
            font.pixelSize: Theme.textSmall
            color: Colors.dim
        }
        // The newest level is in the middle, older ones ripple outwards; each bar has its own fixed
        // share, so the shape varies. No scroll.
        Row {
            Layout.topMargin: 8
            Layout.preferredHeight: 22
            spacing: 3
            Repeater {
                model: 24
                Rectangle {
                    required property int index
                    readonly property real far: Math.abs(index - 11.5) / 2.6
                    readonly property real inner: Audio.levels[Math.min(4, Math.floor(far))] ?? 0
                    readonly property real outer: Audio.levels[Math.min(4, Math.ceil(far))] ?? 0
                    readonly property real share: 0.55 + 0.45 * Math.abs(Math.sin(index * 2.3))
                    readonly property real level: (inner + (outer - inner) * (far % 1)) * share * (1 - far * 0.12)
                    width: 5
                    height: 3 + 19 * (root.metered ? level : 0)
                    radius: 1.5
                    color: root.metered ? Colors.accent : Colors.layer3
                    Behavior on height {
                        NumberAnimation {
                            duration: Motion.fast2
                        }
                    }
                }
            }
        }
    }
}
