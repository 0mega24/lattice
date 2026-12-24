import QtQuick
import qs.services

// Says that a surface covers a part of its screen, for as long as it is `on`.
Item {
    id: root
    required property string name
    property var screen: null
    property bool on: true
    property rect area
    readonly property string key: name + " " + (screen?.name ?? "")
    readonly property var told: [key, screen?.name ?? "", on ? area : null]
    property string last: ""
    function tell() {
        if (last !== "" && last !== key)
            Cover.set(last, "", null);
        last = key;
        Cover.set(...told);
    }
    onToldChanged: tell()
    Component.onCompleted: tell()
    Component.onDestruction: if (last !== "")
        Cover.set(last, "", null)
}
