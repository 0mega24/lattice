import QtQuick

// Counts itself in while `on`, and out again when it ends or goes away: `count` gets 1 or -1.
QtObject {
    id: root
    property bool on: false
    property var count: by => {}
    property bool counted: false
    function sync(want) {
        if (want === counted)
            return;
        counted = want;
        count(want ? 1 : -1);
    }
    onOnChanged: sync(on)
    Component.onCompleted: sync(on)
    Component.onDestruction: sync(false)
}
