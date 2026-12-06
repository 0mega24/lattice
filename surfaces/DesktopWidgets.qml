pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// Clock, media and weather on the wallpaper, only while the screen's focused
// desktop is empty (Shale marks it "f"). Background layer, no input.
PanelWindow {
    id: root
    required property var screen
    readonly property var focusedDesktop: Shale.desktopsFor(screen.name).find(d => d.letter === d.letter.toLowerCase())
    readonly property bool empty: focusedDesktop?.letter === "f"

    visible: Config.desktopWidgets && empty
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "quickshell-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 64
        spacing: 6
        opacity: root.visible ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.slow1
            }
        }
        Label {
            text: Qt.formatTime(clock.date, Config.use24Hour ? "HH:mm" : "h:mm")
            mono: true
            font.pixelSize: 96
            font.weight: Font.Bold
            color: Colors.ink
        }
        Label {
            text: Qt.formatDate(clock.date, "dddd d MMMM").toLowerCase()
            font.pixelSize: Theme.textTitle
            color: Colors.dim
        }
        RowLayout {
            Layout.topMargin: Theme.pad
            spacing: Theme.pad
            RowLayout {
                visible: Weather.ready
                spacing: 8
                Glyph {
                    text: Weather.glyph
                    size: 22
                    color: Colors.accent
                }
                Label {
                    text: Math.round(Weather.temperature) + Weather.unit + "  " + Weather.summary
                    font.pixelSize: Theme.textLarge
                }
            }
            RowLayout {
                visible: Media.active !== null && Media.title !== ""
                spacing: 8
                Glyph {
                    text: Media.playing ? "󰎈" : "󰏤"
                    size: 20
                    color: Colors.accent
                }
                Label {
                    text: Media.title + (Media.artist ? "  ·  " + Media.artist : "")
                    font.pixelSize: Theme.textLarge
                    Layout.maximumWidth: 600
                }
            }
        }
    }
}
