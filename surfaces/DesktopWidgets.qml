pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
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
    readonly property color edge: Colors.alpha(Colors.shade(Colors.baseSat, 0.06), 0.7)

    // Config.desktopItems: which widgets show.
    function has(name) {
        return Config.desktopItems.includes(name);
    }
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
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
    component Ring: Item {
        id: ring
        property real value: 0
        property string text
        property string caption
        implicitWidth: 84
        implicitHeight: 104
        Shape {
            width: 84
            height: 84
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"
                strokeColor: Colors.alpha(Colors.shade(Colors.baseSat, 0.06), 0.55)
                strokeWidth: 10
                PathAngleArc {
                    centerX: 42
                    centerY: 42
                    radiusX: 38
                    radiusY: 38
                    startAngle: 0
                    sweepAngle: 360
                }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: Colors.accent
                strokeWidth: 7
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 42
                    centerY: 42
                    radiusX: 38
                    radiusY: 38
                    startAngle: -90
                    sweepAngle: Math.max(0.5, 360 * Math.min(1, ring.value))
                }
            }
        }
        Ink {
            x: 42 - width / 2
            y: 42 - height / 2
            text: ring.text
            mono: true
            font.pixelSize: 17
            font.weight: Font.Bold
        }
        Soft {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            text: ring.caption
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
                    text: Qt.formatTime(clock.date, Config.use24Hour ? "HH:mm" : "h:mm")
                    mono: true
                    font.pixelSize: 96
                    font.weight: Font.Bold
                }
                Label {
                    visible: left.clockShown
                    text: Qt.formatDate(clock.date, "dddd d MMMM").toLowerCase()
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

    // System and weather, top right.
    DesktopCorner {
        screen: root.screen
        item: machine
        anchors.right: true
        anchors.top: true
        margins.top: Theme.barHeight + 56 - bleed
        margins.right: 64 - bleed
        Widget {
            id: machine
            width: right.width
            height: right.implicitHeight
            ColumnLayout {
                id: right
                width: 320
                spacing: 10
                ColumnLayout {
                    id: system
                    Layout.fillWidth: true
                    visible: root.has("system") && Shale.isPrimary(root.screen.name)
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        Ink {
                            Layout.fillWidth: true
                            text: "System"
                            font.pixelSize: 17
                        }
                        Soft {
                            text: "live"
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Ring {
                            value: SystemStats.cpu / 100
                            text: Math.round(SystemStats.cpu)
                            caption: "cpu %"
                        }
                        Item {
                            Layout.fillWidth: true
                        }
                        // Disk, not the GPU: the GPU needs the full sample, which costs more than a widget is worth.
                        Ring {
                            value: SystemStats.diskPercent
                            text: Math.round(SystemStats.diskPercent * 100)
                            caption: "disk %"
                        }
                        Item {
                            Layout.fillWidth: true
                        }
                        Ring {
                            value: SystemStats.memPercent
                            text: SystemStats.memUsed.toFixed(1)
                            caption: "mem gb"
                        }
                    }
                    Sparkline {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        values: SystemStats.cpuHistory
                        // No glide: it would redraw this surface every frame, all day.
                        interval: 0
                        color: root.ink
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Soft {
                            Layout.fillWidth: true
                            text: SystemStats.temp > 0 ? Math.round(SystemStats.temp) + " °C" : ""
                        }
                        Soft {
                            text: "up " + Math.floor(SystemStats.uptime / 3600) + " h"
                        }
                    }
                }

                // Weather, when a place is set (settings › general).
                RowLayout {
                    Layout.topMargin: system.visible ? 40 : 0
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
