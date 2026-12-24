import QtQuick
import qs.config
import qs.theme
import qs.components

// One piece of work that bd says is ready.
Upright {
    id: root
    property var task
    property bool says: true
    height: Math.round(32 * Config.textScale)
    DashText {
        id: rank
        width: 26 * Config.textScale
        height: parent.height
        text: "P" + (root.task?.priority ?? "")
        color: (root.task?.priority ?? 9) <= 1 ? Colors.yellow : Colors.glassFaint
    }
    DashText {
        x: rank.width + 6
        width: (repo.visible ? repo.x - 10 : parent.width) - x
        height: parent.height
        text: root.task?.title ?? ""
    }
    DashText {
        id: repo
        x: parent.width - width
        visible: root.says
        height: parent.height
        text: root.task?.repo ?? ""
        color: Colors.glassFaint
    }
}
