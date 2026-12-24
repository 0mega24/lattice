import QtQuick

// The menu of a program in the tray, below its icon in the bar.
MenuSheet {
    id: root
    function handleKey(event) {
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Backspace) {
            rows.back();
            return true;
        }
        return menuKey(event);
    }
    RibbonTray {
        width: parent.width
        panel: root
        alone: true
    }
}
