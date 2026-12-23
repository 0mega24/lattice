import QtQuick

// A piece of the controls that is a switch or an act: it stays an icon, and a press is all there is (`acts` of the
// panel, by name). The island says what changed.
ControlPiece {
    id: root
    property bool on: false
    live: on
    acts: true
    onUsed: panel.acts[name]()
}
