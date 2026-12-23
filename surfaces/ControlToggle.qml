import QtQuick

// A piece of the controls that is a switch or an act: a press on it is all there is (`acts` of the panel, by name).
ControlPiece {
    id: root
    property bool on: false
    live: on
    figure: on ? "on" : "off"
    acts: true
    onUsed: panel.acts[name]()
}
