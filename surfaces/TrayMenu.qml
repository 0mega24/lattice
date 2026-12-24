import QtQuick
import qs.config

// The menu of a program in the tray, below its icon in the bar, in the rows of the desktop menu.
Item {
    id: root
    readonly property int letters: Math.round(Config.controlsText * Config.textScale)
    readonly property int rowTall: Math.round(Config.controlsHeight * Config.textScale) - 2
    implicitWidth: Math.round(280 * Config.textScale)
    implicitHeight: rows.implicitHeight + 16

    // The row the keys are for.
    property var chosen: null
    function choose(row) {
        chosen = row;
    }
    function handleKey(event) {
        const k = event.key, all = rows.children.filter(r => r.visible && r.enabled && !r.told && typeof r.activate === "function");
        const up = k === Qt.Key_Up || k === Qt.Key_K || k === Qt.Key_Backtab, down = k === Qt.Key_Down || k === Qt.Key_J || k === Qt.Key_Tab;
        if (up || down) {
            const at = all.indexOf(chosen);
            chosen = all[at < 0 ? up ? all.length - 1 : 0 : (at + (up ? -1 : 1) + all.length) % all.length];
        } else if (chosen && (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)) {
            chosen.activate();
        } else if (k === Qt.Key_Left || k === Qt.Key_Backspace) {
            rows.back();
        } else
            return false;
        return true;
    }
    RibbonTray {
        id: rows
        x: 10
        y: 8
        width: parent.width - 20
        panel: root
        alone: true
    }
}
