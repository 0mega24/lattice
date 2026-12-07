pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Lattice tokens: Carbon structure (8 px grid, 0xProto, flat layers, 2 px
// focus), Material colour (Colors.qml) and motion (Motion.qml).
Singleton {
    // Fonts, text size and corners are settings (data/settings.json); the rest is fixed.
    readonly property string sans: Config.fontSans
    readonly property string mono: Config.fontMono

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

    readonly property int textHint: Math.round(11 * Config.textScale)
    readonly property int textSmall: Math.round(12 * Config.textScale)
    readonly property int textBody: Math.round(14 * Config.textScale)
    readonly property int textLarge: Math.round(16 * Config.textScale)
    readonly property int textTitle: Math.round(20 * Config.textScale)
    readonly property int textDisplay: Math.round(32 * Config.textScale)

    // Chips, rows and buttons, panels. Nested corners are concentric: a shape
    // inset in another gets the outer radius minus the inset (inner()), so
    // r6 rows sit in r14 panels at the 8 px gap. The panel radius is a setting
    // (default 14, Shale's windows); the others follow it.
    readonly property int radiusPanel: Config.radiusPanel
    readonly property int radiusGroup: radiusPanel - 2 // bar groups and the resting island
    readonly property int radiusRow: radiusPanel - gap
    readonly property int radiusChip: Math.max(0, radiusRow - 2)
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
