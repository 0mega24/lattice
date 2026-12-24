pragma Singleton
import QtQuick
import Quickshell
import qs.config
import "../config/fonts.js" as Fonts

// Lattice tokens: Carbon structure (8 px grid, flat layers, 2 px
// focus), Material colour (Colors.qml) and motion (Motion.qml).
Singleton {
    // Fonts, sizes and corners are settings (data/settings.json); the grid is fixed.
    // A font for each use, words, title, typed, key, code and clock: { family, axes, weight }; Label takes
    // them. The bundled font is loaded here, so nothing has to be installed.
    readonly property var faces: Fonts.faces(Config)
    Instantiator {
        model: Fonts.files
        FontLoader {
            required property string modelData
            source: "file://" + Quickshell.shellDir + "/fonts/" + modelData
        }
    }

    readonly property int grid: 8
    readonly property int mini: 2

    // The bar follows Shale's outer window gap (window_gap, 4 in both): groups sit
    // barInset from the screen edge and from each other, and windows start
    // barInset below them.
    readonly property int barInset: Config.barGap
    readonly property int barGroup: Config.barSize
    readonly property int barHeight: barInset + barGroup
    // Shale's outer window gap (config.lua window_gap). The band covers it, so a
    // gapless monocle window starts where a tiled one does.
    readonly property int windowGap: Config.windowGap
    readonly property int rowHeight: Config.rowHeight
    readonly property int pad: 16
    readonly property int gap: 8

    readonly property int textHint: Math.round(11 * Config.textScale)
    readonly property int textBar: Math.round(Config.barText * Config.textScale)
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
    // The cut between the slices of a sheet (the wallpaper ribbon, the launcher).
    readonly property real tan: Math.tan(Config.pickerSlant * Math.PI / 180)
    readonly property int radiusPiece: Config.pieceRadius
    // A slice as low as the bar has corners as much smaller, as the island at rest.
    // Where two slices of the bar meet: the corners are small, so the gap between them has one width from top to bottom.
    readonly property real radiusCut: Math.min(radiusBar, Config.barCut)
    readonly property real radiusBar: radiusPiece * Math.min(1, barGroup / Math.max(1, Config.islandHeight * Config.textScale))
    // The same for what is chosen: only a little.
    readonly property real tanChosen: Math.tan(Config.chosenSlant * Math.PI / 180)
    // The cut that is `e` steps from the middle of the chosen one: its own two (0.5) are the least slanted.
    function cut(e) {
        return tanChosen + (tan - tanChosen) * Math.max(0, Math.min(1, Math.abs(e) - 0.5));
    }
    readonly property int focusWidth: Config.focusWidth
    // Bar peeks stay short: each part at most 18 characters.
    function clip(text) {
        return text.length > 18 ? text.slice(0, 17).replace(/\s+$/, "") + "…" : text;
    }
    function inner(outer, inset) {
        return Math.max(radiusChip, outer - inset);
    }

    readonly property int panelNarrow: Math.round(360 * Config.panelScale)
    readonly property int panelRegular: Math.round(480 * Config.panelScale)
    readonly property int panelWide: Math.round(760 * Config.panelScale)

    readonly property real panelOpacity: Config.panelOpacity
}
