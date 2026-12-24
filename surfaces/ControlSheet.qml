pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The section of one icon: lines of glass that come out below it and run off the screen beside it, as the launcher does. Only a cut
// between two slices has the slant. It is as wide as its content needs and no wider than Config.controlsWidth, but reaches its icon.
Item {
    id: root
    required property string modelData
    property var panel
    readonly property string name: modelData
    readonly property bool open: panel.open === name
    readonly property int letters: panel.letters
    readonly property int fold: panel.fold
    readonly property int rowTall: Math.round(panel.rowTall * 0.86)
    readonly property int levelTall: Math.round(Config.controlsLevel * Config.textScale)
    // The bar goes on: its gap, its corners.
    readonly property real gap: Theme.barInset
    readonly property var chosen: panel.chosen
    readonly property Item body: loader.item

    property real there: open ? 1 : 0
    Behavior on there {
        enabled: root.panel.shown === 1
        Glide {}
    }
    readonly property real out: there * panel.shown
    readonly property var icon: panel.places[name] ?? ({
            x: 0,
            w: 0
        })
    // Where the icon is far from the edge the section stands below it, with both sides straight.
    readonly property bool runs: panel.width - icon.x <= most
    readonly property real most: Config.controlsWidth * Config.textScale
    readonly property real wide: runs ? Math.max(Math.min(body?.wish ?? 0, most), panel.width - icon.x) : Math.min(Math.max(body?.wish ?? 0, icon.w), most)
    readonly property real end: runs ? panel.width : icon.x + icon.w
    readonly property real place: Math.max(Theme.barInset, end - wide)
    // How far the last slice of a line goes on past the edge.
    readonly property real past: runs ? Theme.radiusBar : 0
    // Half a row at the end of a long list says that there is more.
    readonly property real room: Math.min(8.5 * (rowTall + gap), panel.height - panel.high - panel.head - Theme.barInset - gap)
    property real tall: Math.min(body?.height ?? 0, room)
    Behavior on tall {
        enabled: root.out === 1
        Glide {}
    }
    y: panel.high + panel.head + gap
    visible: out > 0.01

    function choose(row) {
        panel.at = name;
        panel.chosen = row;
    }
    function reveal(item) {
        if (!item) {
            view.contentY = 0;
            return;
        }
        const y = item.mapToItem(view.contentItem, 0, 0).y;
        view.contentY = Math.max(0, Math.min(Math.max(0, view.contentHeight - view.height), Math.max(y + item.height - view.height, Math.min(view.contentY, y))));
    }

    // Clicks between the slices stay here.
    MouseArea {
        x: view.x
        width: view.width
        height: view.height
        enabled: root.open
        onWheel: w => w.accepted = true
    }
    Flickable {
        id: view
        // It gets as wide on the way down as it gets deep.
        x: root.panel.mix(root.icon.x, root.place, root.out)
        width: root.end - x
        height: root.tall * root.out
        contentHeight: root.body?.height ?? 0
        clip: true
        interactive: contentHeight > height + 1 && root.out === 1
        boundsBehavior: Flickable.StopAtBounds
        // The one that goes makes room at once.
        opacity: Math.max(0, root.open ? 2 * root.out : 3 * root.out - 2)
        enabled: root.open
        Loader {
            id: loader
            x: root.place - view.x
            width: root.wide
            active: root.there > 0.01
            sourceComponent: ({
                    network: networkC,
                    bluetooth: bluetoothC,
                    source: sourceC,
                    levels: levelsC,
                    battery: batteryC
                })[root.name] ?? null
        }
    }

    Component {
        id: networkC
        ListNetwork {
            panel: root
            onDone: root.panel.parent.forceActiveFocus()
        }
    }
    Component {
        id: bluetoothC
        ListBluetooth {
            panel: root
        }
    }
    Component {
        id: sourceC
        ListSource {
            panel: root
        }
    }
    Component {
        id: levelsC
        ControlLevels {
            panel: root
        }
    }
    Component {
        id: batteryC
        ListBattery {
            panel: root
        }
    }
}
