import QtQuick
import qs.config
import qs.theme
import qs.services
import qs.components

// An agent of herdr: its square is lit while it works, and yellow when it waits for the user.
Upright {
    id: root
    property var agent
    property bool says: true
    readonly property string now: agent?.status ?? ""
    height: Math.round(32 * Config.textScale)
    Rectangle {
        id: lamp
        anchors.verticalCenter: parent.verticalCenter
        width: 14
        height: 14
        radius: Theme.radiusChip
        color: root.now === "working" ? Colors.accent : root.now === "blocked" ? Colors.yellow : Colors.alpha(Colors.glassInk, 0.22)
    }
    DashText {
        id: name
        x: lamp.width + 12
        width: Math.min(implicitWidth, parent.width - x)
        height: parent.height
        text: root.agent ? Work.nameOf(root.agent) : ""
    }
    DashText {
        x: name.x + name.width + 12
        width: parent.width - x
        visible: root.says && width > 40
        height: parent.height
        text: Tr.has("agent." + root.now) ? Tr.t("agent." + root.now) : root.now
        color: Colors.glassFaint
    }
}
