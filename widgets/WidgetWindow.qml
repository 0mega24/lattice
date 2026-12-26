pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// One desktop widget in a surface of its own size: a screen-sized one for all of them costs three
// full buffers per screen (100 MB at 4K), and each change redraws it. Clicks go through to the
// wallpaper. Words stand on the picture with a shadow; a ground of glass is there for who wants one (widgetOpacity).
PanelWindow {
    id: win
    required property string modelData
    readonly property string item: modelData.split(":")[0]
    readonly property bool plain: item === "clock" || Config.widgetOpacity === 0
    readonly property var entry: Widgets.find(modelData)
    readonly property var home: entry ? Widgets.screenFor(entry.screen) : null
    readonly property bool primary: home !== null && Shale.isPrimary(home.name)
    readonly property bool empty: home !== null && !Shale.coveredOn(home.name)
    readonly property bool selected: Widgets.selected.includes(modelData)
    // The readings run while the widget may show: what makes it ready can come from them.
    readonly property bool open: home !== null && (Widgets.editing || Config.desktopWidgets === "always" || (Config.desktopWidgets === "desktop" && empty))
    readonly property bool shown: open && (Widgets.editing || (body.item?.ready ?? false))
    // Readings and music bars rest under tiled windows, once there is something to show: each change draws the words and their shadow.
    readonly property bool awake: open && (empty || idle || Widgets.editing)
    readonly property rect place: Widgets.rect(modelData)
    readonly property int pad: entry ? Widgets.pad(entry) : 0
    readonly property bool idle: !(body.item?.ready ?? false)
    // The layer of the picture that it is behind, where this picture has it.
    readonly property string layered: DeepClock.cuts[Widgets.depths[modelData]] ? Widgets.depths[modelData] : ""
    readonly property string by: layered ? DeepClock.mapOf(layered) : ""
    // It leans away from the pointer, less the deeper it is. A card stands still.
    readonly property real lean: plain && !Widgets.editing ? Stage.weight(layered) : 0
    onIdleChanged: Widgets.rest(modelData, idle)
    // Under something that is open: out, so no half of it sticks out.
    readonly property bool under: home !== null && !Widgets.editing && Cover.hides(home.name, Widgets.content(modelData))

    Component.onCompleted: Widgets.rest(modelData, idle)

    screen: home ?? Quickshell.screens[0]
    // Not by its size: a layout in a hidden window is never measured, so it would stay hidden.
    visible: home !== null && face.opacity > 0
    implicitWidth: Math.max(1, face.width)
    implicitHeight: Math.max(1, face.height)
    anchors {
        left: true
        top: true
    }
    margins {
        left: place.x
        top: place.y
    }
    color: "transparent"
    // Only the shortcuts take the pointer, and not while they are being arranged.
    mask: item === "shortcuts" && !Widgets.editing ? null : none
    Region {
        id: none
    }
    exclusionMode: ExclusionMode.Ignore
    // Above the windows while they are being arranged.
    WlrLayershell.layer: Widgets.editing ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.namespace: plain ? "quickshell-widgets" : "quickshell-card"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        id: face
        width: Math.ceil((body.item?.implicitWidth ?? 0) + 2 * win.pad)
        height: Math.ceil((body.item?.implicitHeight ?? 0) + 2 * win.pad)
        onWidthChanged: Widgets.measure(win.modelData, width, height)
        onHeightChanged: Widgets.measure(win.modelData, width, height)
        radius: Theme.radiusPanel
        color: win.plain ? "transparent" : Colors.alpha(Colors.shade(Colors.baseSat, 0.12), Config.widgetOpacity)
        // Steps out while a new wallpaper comes in.
        opacity: win.shown && !win.under && !(Wallpapers.changing && win.primary) ? 1 : 0
        Behavior on opacity {
            id: step
            StepBack {
                comes: step.targetValue > 0
            }
        }
        Brackets {
            anchors.fill: parent
            visible: Widgets.editing && (win.selected || Widgets.under === win.modelData)
            color: Colors.alpha(Colors.wallInk, win.selected ? 1 : 0.5)
        }
        Item {
            id: whole
            anchors.fill: parent
            Loader {
                id: body
                x: win.pad + Stage.lean.x * win.lean
                y: win.pad + Stage.lean.y * win.lean
                layer.enabled: win.plain
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "black"
                    shadowOpacity: 0.75
                    shadowBlur: 0.5
                    shadowVerticalOffset: 1
                    blurMax: 16
                }
                sourceComponent: win.home ? ({
                        clock: clockC,
                        system: systemC,
                        storage: storageC,
                        media: mediaC,
                        weather: weatherC,
                        date: dateC,
                        calendar: calendarC,
                        shortcuts: shortcutsC
                    })[win.item] : null
            }
        }
        ShaderEffectSource {
            id: flat
            sourceItem: behind.on ? whole : null
            hideSource: behind.ready
            visible: false
        }
        Behind {
            id: behind
            anchors.fill: parent
            on: win.by !== ""
            by: win.by
            source: flat
            screen: win.home
            place: Qt.vector4d(win.place.x / (win.home?.width ?? 1), win.place.y / (win.home?.height ?? 1), width / (win.home?.width ?? 1), height / (win.home?.height ?? 1))
        }
    }

    Component {
        id: clockC
        ClockWidget {}
    }
    Component {
        id: systemC
        SystemWidget {
            live: win.awake
        }
    }
    Component {
        id: storageC
        StorageWidget {
            live: win.awake
        }
    }
    Component {
        id: mediaC
        MediaWidget {
            live: win.shown && win.awake
        }
    }
    Component {
        id: weatherC
        WeatherWidget {}
    }
    Component {
        id: dateC
        DateWidget {}
    }
    Component {
        id: calendarC
        CalendarWidget {}
    }
    Component {
        id: shortcutsC
        ShortcutsWidget {
            screen: win.home
            place: win.place
        }
    }
}
