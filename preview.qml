import QtQuick
import Quickshell
import "lock"

ShellRoot {
    LockBackdrop {
        id: backdrop
    }
    QtObject {
        id: previewContext
        property bool busy: false
        property bool responseRequired: true
        property bool responseVisible: false
        property string status: Tr.t("lock.previewOnly")
        function submit(value) {
            status = Tr.t("lock.previewUse");
        }
        function cancel() {
            status = Tr.t("lock.previewClose");
        }
    }
    FloatingWindow {
        id: window
        visible: backdrop.ready
        implicitWidth: 1100
        implicitHeight: 720
        title: "Quickshell lock screen preview"
        onVisibleChanged: {
            if (!visible && backdrop.ready)
                Qt.quit();
        }
        LockSurface {
            anchors.fill: parent
            context: previewContext
            preview: true
            snapshot: window.screen ? (backdrop.snapshots[window.screen.name] || "") : ""
        }
    }
}
