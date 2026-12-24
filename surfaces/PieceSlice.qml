import QtQuick

// A slice of the bar that is a piece of the ribbon by itself, not one of the status slices.
StatusSlice {
    required property var bar
    band: bar.band
    shown: what.there ?? true
    inside: bar.joined(name)
    leads: bar.ends(name, 0)
    trails: bar.ends(name, -1)
    onPressed: bar.openPiece(name, this)
    onPressedTwice: bar.openRibbon(name, this, false)
}
