pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Lattice tokens: Carbon structure (8 px grid, 0xProto, flat layers, 2 px
// focus), Material colour (Colors.qml) and motion (Motion.qml).
Singleton {
    // The terminal's font (ghostty): Propo for words, Mono for keys and numbers.
    readonly property string sans: "0xProto Nerd Font Propo"
    readonly property string mono: "0xProto Nerd Font Mono"

    readonly property int grid: 8
    readonly property int mini: 2

    // The bar follows Shale's outer window gap (window_gap = 4): groups sit
    // barInset from the screen edge and from each other, and windows start
    // barInset below them.
    readonly property int barInset: 4
    readonly property int barGroup: 32
    readonly property int barHeight: barInset + barGroup
    // Shale's outer window gap (config.lua window_gap). The band covers it, so a
    // gapless monocle window starts where a tiled one does.
    readonly property int windowGap: 4
    readonly property int rowHeight: 36
    readonly property int pad: 16
    readonly property int gap: 8

    readonly property int textHint: 11
    readonly property int textSmall: 12
    readonly property int textBody: 14
    readonly property int textLarge: 16
    readonly property int textTitle: 20
    readonly property int textDisplay: 32

    // Chips, rows and buttons, panels. Nested corners are concentric: a shape
    // inset in another gets the outer radius minus the inset (inner()), so
    // r6 rows sit in r14 panels at the 8 px gap. Panels match Shale's windows.
    readonly property int radiusChip: 4
    readonly property int radiusRow: 6
    readonly property int radiusPanel: 14
    readonly property int radiusGroup: 12 // bar groups and the resting island; near Shale's 14 px window corners
    readonly property int focusWidth: 2
    // Bar peeks stay short: each part at most 18 characters.
    function clip(text) {
        return text.length > 18 ? text.slice(0, 17).replace(/\s+$/, "") + "…" : text;
    }
    function inner(outer, inset) {
        return Math.max(radiusChip, outer - inset);
    }

    readonly property int panelNarrow: 360
    readonly property int panelRegular: 480
    readonly property int panelWide: 760

    readonly property real panelOpacity: Config.panelOpacity
}
