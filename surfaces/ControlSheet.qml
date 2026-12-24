pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.theme
import qs.components

// What the open icon has: slices of glass below the group, on its slant and as wide as it. They come out from under
// the bar and get longer with it. Open, the width never changes; the depth does, on the way.
Item {
    id: root
    property var panel
    readonly property string goal: panel.open
    readonly property real gap: Config.pieceGap
    readonly property real tan: panel.tan
    readonly property int letters: panel.letters
    readonly property int fold: panel.fold
    readonly property int rowTall: Math.round(panel.rowTall * 0.86)
    readonly property int levelTall: Math.round(Config.controlsLevel * Config.textScale)
    readonly property var chosen: panel.chosen
    readonly property Item body: {
        for (let i = 0; i < bodies.count; i++)
            if (bodies.itemAt(i)?.modelData === goal)
                return bodies.itemAt(i).item;
        return null;
    }
    // Half a row at the end of a long list says that there is more.
    readonly property real room: Math.min(8.5 * (rowTall + gap), panel.height - panel.high - panel.head - Theme.barInset - gap)
    property real tall: body ? Math.min(body.height, room) + gap : 0
    Behavior on tall {
        enabled: root.panel.shown === 1
        Glide {}
    }
    readonly property real deep: tall * panel.shown
    height: deep

    // How far an item of the list is to the side at its height now.
    function lean(item) {
        let y = panel.head + gap + item.height / 2 - view.contentY;
        for (let i = item; i && i !== view.contentItem; i = i.parent)
            y += i.y;
        return panel.lean(y);
    }
    function choose(row) {
        panel.at = goal;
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
    onGoalChanged: view.contentY = 0

    Flickable {
        id: view
        // No longer than the group while that grows.
        x: root.panel.reach - root.x + root.panel.lean(root.panel.head + root.deep)
        y: root.gap
        width: root.width - x
        height: Math.max(0, root.deep - root.gap)
        contentHeight: root.body?.height ?? 0
        clip: true
        interactive: contentHeight > height + 1 && root.panel.shown === 1
        boundsBehavior: Flickable.StopAtBounds
        opacity: root.panel.shown
        Repeater {
            id: bodies
            model: root.panel.names.filter(n => root.panel.pieces[n].sheet)
            Loader {
                id: one
                required property string modelData
                property real there: modelData === root.goal ? 1 : 0
                Behavior on there {
                    enabled: root.panel.shown === 1
                    Glide {}
                }
                x: -view.x
                width: root.width
                active: there > 0.01
                sourceComponent: root.panel.pieces[modelData].sheet
                // The old one is gone before the new one is there.
                opacity: Math.max(0, 2 * there - 1)
                enabled: modelData === root.goal
            }
        }
    }
}
