pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.theme
import qs.services
import qs.components

// One desktop widget in a surface of its own size: a screen-sized one for all of them costs three
// full buffers per screen (100 MB at 4K), and each change redraws it. Clicks go through to the
// wallpaper. The clock has no card, so it has the namespace without blur.
PanelWindow {
    id: win
    required property string modelData
    readonly property string item: modelData.split(":")[0]
    readonly property bool plain: item === "clock"
    readonly property var entry: Widgets.find(modelData)
    readonly property var home: entry ? Widgets.screenFor(entry.screen) : null
    readonly property bool primary: home !== null && Shale.isPrimary(home.name)
    readonly property bool empty: home !== null && !Shale.coveredFor(home.name)
    readonly property bool selected: Widgets.selected.includes(modelData)
    // The readings run while the widget may show: what makes it ready can come from them.
    readonly property bool open: home !== null && (Widgets.editing || Config.desktopWidgets === "always" || (Config.desktopWidgets === "desktop" && empty))
    readonly property bool shown: open && (Widgets.editing || (body.item?.ready ?? false))
    readonly property rect place: Widgets.rect(modelData)
    // Room around the content: the card's padding, or the clock's outline.
    readonly property int pad: plain ? 4 : 14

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
    mask: Region {}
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
        color: win.plain ? "transparent" : Colors.alpha(Colors.layer1, Config.widgetOpacity)
        border.width: win.selected ? Theme.focusWidth : win.plain && !Widgets.editing ? 0 : 1
        border.color: win.selected ? Colors.accent : Colors.alpha(Colors.ink, Widgets.editing ? 0.3 : 0.07)
        // Steps out while a new wallpaper comes in.
        opacity: win.shown && !(Wallpapers.changing && win.primary) ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.slow1
            }
        }
        Loader {
            id: body
            x: win.pad
            y: win.pad
            sourceComponent: win.home ? ({
                    clock: clockC,
                    system: systemC,
                    storage: storageC,
                    media: mediaC,
                    weather: weatherC,
                    date: dateC,
                    calendar: calendarC
                })[win.item] : null
        }
    }

    Component {
        id: clockC
        ClockWidget {}
    }
    Component {
        id: systemC
        SystemWidget {
            live: win.open
        }
    }
    Component {
        id: storageC
        StorageWidget {
            live: win.open
        }
    }
    Component {
        id: mediaC
        MediaWidget {
            // Only on an open desktop: under a translucent window each frame makes the compositor blur it again.
            live: win.open && win.empty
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
}
