import QtQuick

// A slice of the bar that is a piece of the ribbon by itself, not one of the status slices.
StatusSlice {
    required property var bar
    band: bar.band
    shown: what.there ?? true
    inside: bar.joined(name)
    onPressed: bar.openPiece(name, this)
}
