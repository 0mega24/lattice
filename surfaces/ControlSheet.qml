pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// The section of one icon: slices of glass that come out of it. Its right side goes on where that of the icon ends, on the one slant,
// and it is as wide as its content needs, never wider than Config.controlsWidth. Another icon: this one goes back into its own.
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
    readonly property real gap: Config.pieceGap
    readonly property real tan: panel.tan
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
    readonly property real wide: Math.min(Math.max(body?.wish ?? 0, icon.w), Config.controlsWidth * Config.textScale)
    readonly property real place: Math.max(Theme.barInset, icon.x + icon.w - wide)
    // Half a row at the end of a long list says that there is more.
    readonly property real room: Math.min(8.5 * (rowTall + gap), panel.height - panel.high - panel.head - Theme.barInset - gap)
    property real tall: Math.min(body?.height ?? 0, room)
    Behavior on tall {
        enabled: root.out === 1
        Glide {}
    }
    y: panel.high + panel.head + gap
    visible: out > 0.01

    // How far an item of the list is to the side at its height now.
    function lean(item) {
        let y = panel.head + gap + item.height / 2 - view.contentY;
        for (let i = item; i && i !== view.contentItem; i = i.parent)
            y += i.y;
        return panel.lean(y);
    }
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
        x: root.panel.mix(root.icon.x, root.place, root.out) + root.panel.lean(root.panel.head + root.gap + height)
        width: root.icon.x + root.icon.w - x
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
