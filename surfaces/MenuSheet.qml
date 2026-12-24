import QtQuick
import qs.config
import qs.theme
import qs.components

// The ground of a menu (tray, desktop, dock): the rows of the ribbon, as wide as their words need and no taller than a part of the
// screen (Config.menuHeight); more than that scrolls. Its content is a Column of RibbonRow.
Item {
    id: root
    default property alias content: holder.data
    readonly property Item rows: holder.children[0] ?? null
    // The height there is.
    property real room: 1000
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property int rowTall: Math.round(Config.controlsHeight * Config.textScale) - 2
    readonly property var entries: rows ? [...rows.children].filter(r => r.visible && typeof r.activate === "function") : []
    // Without a sign in any row the words start at the edge.
    readonly property bool signs: entries.some(r => r.icon !== "" || r.picture !== "")
    implicitWidth: Math.round(Math.max(200 * Config.textScale, Math.min(440 * Config.textScale, Math.max(0, ...entries.map(r => r.natural)) + 20 + (view.interactive ? 6 : 0))))
    implicitHeight: Math.min((rows?.implicitHeight ?? 0) + 16, room * Config.menuHeight)

    // The row the keys are for.
    property var chosen: null
    function choose(row) {
        chosen = row;
        if (!row)
            return;
        const y = row.mapToItem(holder, 0, 0).y;
        view.contentY = Math.max(0, Math.min(view.contentHeight - view.height, Math.max(y + row.height - view.height, Math.min(view.contentY, y))));
    }
    function handleKey(event) {
        return menuKey(event);
    }
    // Arrows and tab, enter, or the letter of a row.
    function menuKey(event) {
        const k = event.key, all = entries.filter(r => r.enabled && !r.told);
        const up = k === Qt.Key_Up || k === Qt.Key_Backtab, down = k === Qt.Key_Down || k === Qt.Key_Tab;
        if (up || down) {
            const at = all.indexOf(chosen);
            choose(all[at < 0 ? up ? all.length - 1 : 0 : (at + (up ? -1 : 1) + all.length) % all.length] ?? null);
        } else if (chosen && (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)) {
            chosen.activate();
        } else {
            const text = event.modifiers & (Qt.ControlModifier | Qt.AltModifier) ? "" : event.text;
            const hit = text && (all.find(r => r.key === text) ?? all.find(r => r.key.toLowerCase() === text.toLowerCase()));
            if (!hit)
                return false;
            hit.activate();
        }
        return true;
    }
    Flickable {
        id: view
        x: 10
        y: 8
        width: parent.width - 20
        height: parent.height - 16
        contentHeight: root.rows?.implicitHeight ?? 0
        interactive: contentHeight > height + 1
        clip: interactive
        boundsBehavior: Flickable.StopAtBounds
        Behavior on contentY {
            enabled: !view.moving
            Glide {}
        }
        Item {
            id: holder
            width: view.width - (view.interactive ? 6 : 0)
            height: view.contentHeight
        }
    }
    Rail {
        x: root.width - 11
        y: 8
        height: view.height
        visible: view.interactive
        slant: 0
        share: view.height / Math.max(1, view.contentHeight)
        at: view.contentY / Math.max(1, view.contentHeight - view.height)
        onAsked: at => view.contentY = at * (view.contentHeight - view.height)
    }
}
