pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.theme
import qs.services
import qs.components

// The desktop: widgets on the wallpaper (the right-click menu is in Wallpaper.qml). Shown while
// no tiled or full-screen window covers the screen; floating windows sit on
// top of them. Widgets have no tile: their text carries its own contrast
// (white ink with a dark outline), so they read on any wallpaper. They poll
// only while shown.
Scope {
    id: root
    required property var screen
    readonly property bool empty: !Shale.coveredFor(screen.name)
    readonly property bool shown: Config.desktopWidgets === "always" || (Config.desktopWidgets === "desktop" && empty)
    // Near-white and near-black tinted with the theme's hue, in both modes: the
    // wallpaper, not the panel ground, sits behind them.
    readonly property color ink: Colors.shade(Colors.baseSat * 0.6, 0.95)
    readonly property color soft: Colors.shade(Colors.baseSat * 0.8, 0.86)
    // The dark edge around every mark, so the ink and the accent read on busy wallpapers.
    readonly property color dark: Colors.shade(Colors.baseSat, 0.06)
    readonly property color edge: Colors.alpha(dark, 0.7)
    readonly property color mark: Colors.light ? Colors.mix(Colors.accent, ink, 0.5) : Colors.accent
    readonly property var tones: [ink, Colors.yellowOnDark, Colors.redOnDark]
    // The empty part of a level.
    readonly property color trough: Colors.alpha(ink, 0.24)

    // Config.desktopItems: which widgets show.
    function has(name) {
        return Config.desktopItems.includes(name);
    }
    // The stats run only while the widgets show.
    function track(on) {
        SystemStats.users += on ? 1 : -1;
    }
    onShownChanged: track(shown)
    // The level bars move only on an open desktop: under a translucent window each frame
    // makes the compositor blur it again.
    readonly property bool metered: shown && empty
    onMeteredChanged: Audio.meterUsers += metered ? 1 : -1
    Component.onCompleted: {
        if (shown)
            track(true);
    }
    Component.onDestruction: {
        if (shown)
            track(false);
        if (metered)
            Audio.meterUsers--;
    }

    component Ink: Label {
        color: root.ink
        font.weight: Font.DemiBold
        style: Text.Outline
        styleColor: root.edge
    }
    component Soft: Label {
        style: Text.Outline
        styleColor: root.edge
        color: root.soft
        mono: true
        font.pixelSize: 13
        font.weight: Font.DemiBold
    }
    // A widget: fades with the desktop.
    component Widget: Item {
        opacity: root.shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.slow1
            }
        }
    }
    // A line of the readout: name, a quiet note, the value.
    component Line: RowLayout {
        id: line
        property string name
        property string note
        property string value
        property string unit
        Layout.fillWidth: true
        spacing: 8
        Ink {
            text: line.name
        }
        Soft {
            Layout.fillWidth: true
            text: line.note
        }
        Ink {
            text: line.value
        }
        Soft {
            visible: line.unit !== ""
            text: line.unit
        }
    }

    // Clock, date and now playing, bottom left.
    DesktopCorner {
        screen: root.screen
        item: nowPlaying
        anchors.left: true
        anchors.bottom: true
        margins.left: 64 - bleed
        margins.bottom: 64 - bleed
        Widget {
            id: nowPlaying
            width: left.implicitWidth
            height: left.implicitHeight
            ColumnLayout {
                id: left
                spacing: 6
                readonly property bool clockShown: root.has("clock") && Shale.isPrimary(root.screen.name)
                Ink {
                    visible: left.clockShown
                    text: Qt.formatTime(Clock.date, Config.use24Hour ? "HH:mm" : "h:mm")
                    mono: true
                    font.pixelSize: 96
                    font.weight: Font.Bold
                }
                Label {
                    visible: left.clockShown
                    text: Qt.formatDate(Clock.date, "dddd d MMMM").toLowerCase()
                    mono: true
                    font.pixelSize: Theme.textTitle
                    font.weight: Font.DemiBold
                    color: root.soft
                    style: Text.Outline
                    styleColor: root.edge
                }
                RowLayout {
                    id: media
                    Layout.topMargin: Theme.pad
                    visible: root.has("media") && Shale.isPrimary(root.screen.name) && Media.active !== null && Media.title !== ""
                    spacing: 14
                    Image {
                        Layout.alignment: Qt.AlignTop
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 56
                        source: Media.art
                        sourceSize: Qt.size(112, 112)
                        fillMode: Image.PreserveAspectCrop
                        visible: source.toString() !== ""
                    }
                    ColumnLayout {
                        Layout.alignment: Qt.AlignTop
                        spacing: 2
                        Ink {
                            Layout.maximumWidth: 280
                            text: Media.title
                            font.pixelSize: 17
                            elide: Text.ElideRight
                        }
                        Soft {
                            Layout.maximumWidth: 280
                            text: Media.artist
                            elide: Text.ElideRight
                        }
                        // The live level, under the song and hanging down from it: the
                        // newest level in the middle, older ones ripple outwards; each
                        // bar has its own fixed share, so the shape varies. No scroll.
                        Row {
                            id: meter
                            Layout.topMargin: 6
                            Layout.preferredHeight: 48
                            spacing: 3
                            visible: Media.playing
                            Repeater {
                                model: 24
                                Rectangle {
                                    required property int index
                                    readonly property real far: Math.abs(index - 11.5) / 2.6
                                    readonly property real inner: Audio.levels[Math.min(4, Math.floor(far))] ?? 0
                                    readonly property real outer: Audio.levels[Math.min(4, Math.ceil(far))] ?? 0
                                    readonly property real share: 0.55 + 0.45 * Math.abs(Math.sin(index * 2.3))
                                    readonly property real level: (inner + (outer - inner) * (far % 1)) * share * (1 - far * 0.12)
                                    anchors.top: parent.top
                                    width: 7
                                    // Still while hidden: an unseen change of size also draws a frame.
                                    height: 6 + 42 * (meter.visible && root.metered ? level : 0)
                                    radius: 2
                                    color: Colors.accent
                                    Behavior on height {
                                        NumberAnimation {
                                            duration: 90
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // The machine, bottom right: a line per part it really has, a graph for the ones at work.
    DesktopCorner {
        screen: root.screen
        item: machine
        anchors.right: true
        anchors.bottom: true
        margins.right: 0
        margins.bottom: 0
        bleed: 0
        Widget {
            id: machine
            readonly property bool wanted: root.has("system") && Shale.isPrimary(root.screen.name)
            width: wanted ? 312 + 64 + 88 : 0
            height: wanted ? readout.implicitHeight + 64 + 72 : 0

            // A soft dark ground, so the readout holds on a bright wallpaper; no edge to see.
            RectangularShadow {
                anchors.fill: readout
                radius: Theme.radiusPanel
                spread: 6
                blur: 64
                color: Colors.alpha(root.dark, 0.6)
            }
            ColumnLayout {
                id: readout
                x: 88
                y: 72
                width: 312
                spacing: 12
                readonly property var shown: SystemStats.top(SystemStats.loads, 4, l => SystemStats.mean(l.key))
                readonly property int folded: SystemStats.loads.length - shown.length
                Repeater {
                    // By number: the readings are a new list each time, the lines stay.
                    model: readout.shown.length
                    ColumnLayout {
                        id: part
                        required property int index
                        readonly property var load: readout.shown[index] ?? SystemStats.loads[0]
                        Layout.fillWidth: true
                        spacing: 3
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Ink {
                                text: part.load.name
                            }
                            Soft {
                                Layout.fillWidth: true
                                text: part.load.role
                            }
                            Ink {
                                text: part.load.asleep ? "asleep" : Math.round(part.load.load) + " %"
                            }
                            Ink {
                                Layout.preferredWidth: 34
                                horizontalAlignment: Text.AlignRight
                                text: part.load.temp > 0 ? Math.round(part.load.temp) + "°" : ""
                                color: root.tones[SystemStats.heatLevel(part.load.temp)]
                            }
                        }
                        Sparkline {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            visible: part.load.live
                            capacity: SystemStats.points
                            values: SystemStats.history[part.load.key] ?? []
                            // No glide: it would redraw this surface every frame, all day.
                            interval: 0
                            color: root.mark
                        }
                    }
                }
                Soft {
                    visible: readout.folded > 0
                    text: readout.folded + " more, all quieter"
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Line {
                        name: "Memory"
                        value: SystemStats.memUsed.toFixed(1)
                        unit: "of " + Math.round(SystemStats.memTotal) + " GB"
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 5
                        radius: 2
                        color: root.trough
                        Rectangle {
                            width: Math.round(parent.width * SystemStats.memPercent)
                            height: parent.height
                            radius: 2
                            color: root.mark
                        }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: SystemStats.volumes.length > 0
                    spacing: 5
                    Line {
                        name: "Storage"
                        note: SystemStats.drives.length + (SystemStats.drives.length === 1 ? " drive" : " drives")
                        value: SystemStats.size(SystemStats.free)
                        unit: "free"
                    }
                    VolumeBlocks {
                        Layout.fillWidth: true
                        empty: root.trough
                        tones: [Colors.alpha(root.ink, 0.72), Colors.yellowOnDark, Colors.redOnDark]
                    }
                    RowLayout {
                        id: fullest
                        readonly property var volume: SystemStats.fullest
                        spacing: 6
                        Soft {
                            text: "fullest"
                        }
                        Soft {
                            text: fullest.volume ? fullest.volume.mount + "  " + Math.round(100 * fullest.volume.used / fullest.volume.total) + " %" : ""
                            color: root.tones[fullest.volume ? SystemStats.fullLevel(fullest.volume) : 0]
                        }
                    }
                }
            }
        }
    }

    // Weather, top right.
    DesktopCorner {
        screen: root.screen
        item: weather
        anchors.right: true
        anchors.top: true
        margins.top: Theme.barHeight + 56 - bleed
        margins.right: 64 - bleed
        Widget {
            id: weather
            width: right.width
            height: right.implicitHeight
            ColumnLayout {
                id: right
                width: 320
                spacing: 10

                // Weather, when a place is set (settings › general).
                RowLayout {
                    visible: root.has("weather") && Weather.ready
                    spacing: 14
                    Glyph {
                        text: Weather.glyph
                        size: 34
                        color: Colors.yellow
                    }
                    ColumnLayout {
                        spacing: 0
                        Ink {
                            text: Math.round(Weather.temperature) + "°"
                            mono: true
                            font.pixelSize: 34
                            font.weight: Font.Bold
                        }
                        Soft {
                            text: [Weather.place, Weather.summary].filter(s => s).join(" · ")
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: Weather.ready && Weather.next.length > 0
                    Repeater {
                        model: Weather.next
                        ColumnLayout {
                            id: hour
                            required property real modelData
                            required property int index
                            Layout.fillWidth: true
                            spacing: 2
                            Soft {
                                Layout.alignment: Qt.AlignHCenter
                                text: "+" + (hour.index + 1) + "h"
                            }
                            Ink {
                                Layout.alignment: Qt.AlignHCenter
                                text: Math.round(hour.modelData) + "°"
                                mono: true
                            }
                        }
                    }
                }
            }
        }
    }
}
