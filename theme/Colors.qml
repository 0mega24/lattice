pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Every colour comes from the wallpaper (gowall, see Wallpapers.qml): layers
// take the base tone's hue, the accent takes the seed. Red, green and
// yellow do not follow it, so their meaning holds on any wallpaper; they are settings.
Singleton {
    id: root
    readonly property bool light: Config.mode === "light"
    readonly property color seed: Store.seedColor
    readonly property color base: Store.baseColor

    // A grey base has no hue (hslHue is -1): keep the layers neutral then.
    readonly property bool baseNeutral: base.hslHue < 0 || base.hslSaturation < 0.03
    readonly property real baseHue: Math.max(0, base.hslHue)
    readonly property real baseSat: Math.min(0.4, Math.max(0.08, base.hslSaturation * 1.6)) * Config.colourTint
    function shade(s, l) {
        return Qt.hsla(baseHue, baseNeutral ? 0 : Math.min(1, s), l, 1);
    }
    // The accent keeps the character of the wallpaper's own colour. Both knobs are settings: how far a
    // dark colour is lifted (in light mode: how far a light one is lowered) and how strong it gets.
    function accentFor(c) {
        const hue = Math.max(0, c.hslHue), grey = c.hslHue < 0 || c.hslSaturation < 0.12;
        const s = grey ? c.hslSaturation : Math.min(0.9, Math.max(0.25, c.hslSaturation * Config.accentStrength));
        const l = light ? Math.min(1 - Config.accentLift, Math.max(0.3, c.hslLightness)) : Math.min(0.85, Math.max(Config.accentLift, c.hslLightness));
        return Qt.hsla(hue, s, l, 1);
    }
    // A colour of the user's own, when it is one.
    function own(text, usual) {
        return /^#[0-9a-fA-F]{6}$/.test(text) ? text : usual;
    }
    // Relative luminance.
    function luminance(c) {
        const f = v => v <= 0.04 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
    }
    function mix(a, b, t) {
        return Qt.rgba(a.r * (1 - t) + b.r * t, a.g * (1 - t) + b.g * t, a.b * (1 - t) + b.b * t, 1);
    }
    // Between two colours, their density too.
    function blend(a, b, t) {
        return alpha(mix(a, b, t), a.a * (1 - t) + b.a * t);
    }
    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    readonly property real lift: Config.groundLight
    // Carbon layers: the ground, then flat steps of the same tone.
    readonly property color ground: light ? shade(baseSat * 1.3, 0.955 - lift) : shade(baseSat * 1.1, 0.085 + lift)
    readonly property color layer1: light ? shade(baseSat, 0.99 - lift) : shade(baseSat, 0.12 + lift)
    // Layers 2 and 3 are tints, not paint: cards, fields and chips let the
    // panel's blur show through, like the panel lets the wallpaper through.
    readonly property color layer2: light ? alpha(shade(baseSat * 1.1, 0.86 - lift), 0.5) : alpha(shade(baseSat * 0.95, 0.22 + lift), 0.5)
    readonly property color layer3: light ? alpha(shade(baseSat * 1.1, 0.8 - lift), 0.6) : alpha(shade(baseSat * 0.95, 0.28 + lift), 0.6)
    readonly property color rule: light ? shade(baseSat * 0.8, 0.84) : shade(baseSat * 0.9, 0.2)
    readonly property color ink: light ? shade(baseSat, 0.14) : shade(baseSat * 0.6, 0.92)
    readonly property color dim: light ? shade(baseSat * 0.6, 0.42) : shade(baseSat * 0.8, 0.7)
    readonly property color faint: light ? shade(baseSat * 0.5, 0.6) : shade(baseSat * 0.6, 0.5)
    readonly property color accent: accentFor(seed)
    // Words on the accent: dark or white, whichever reads better.
    readonly property color onAccent: luminance(accent) < 0.18 ? "#ffffff" : Qt.hsla(Math.max(0, seed.hslHue), 0.5, 0.12, 1)
    // Selected rows: a tonal fill between the layer and the accent.
    readonly property color selected: alpha(mix(layer2, accent, light ? 0.3 : 0.32), 0.6)

    readonly property color red: own(Config.colourRed, light ? "#a52c50" : "#ffa0b6")
    readonly property color green: own(Config.colourGreen, light ? "#416c51" : "#b4c6a7")
    readonly property color yellow: own(Config.colourYellow, light ? "#8a6a1a" : "#ecd39a")
    // For marks on the wallpaper over a dark ground, in both modes.
    readonly property color redOnDark: own(Config.colourRed, "#ffa0b6")
    readonly property color yellowOnDark: own(Config.colourYellow, "#ecd39a")

    // The launcher and the words of the wallpaper picker. The same roles as the user's own programs get from this
    // palette (shell.qml: Vesktop, Spotify; gowall: the terminal, Zed): the dark tone of the terminal, thin enough
    // that the blurred windows below show (Config.glassShows), no line around it, ink and a muted tone for words, the container for what is chosen. The
    // accent is only for keys, signs and icons.
    // The base's own colour, never strong: a loud ground fights with the accent (rust and blue).
    readonly property real glassSat: baseNeutral ? 0 : Math.min(0.2, base.hslSaturation) * Config.colourTint
    readonly property color raised: light ? shade(glassSat * 1.4, 0.945 - lift) : shade(glassSat, 0.12 + lift)
    // Light glass over dark windows turns grey: it is denser.
    readonly property color glass: alpha(raised, light ? (1 + Config.launcherGlass) / 2 : Config.launcherGlass)
    // The bands the bar opens into: more words on them than on the launcher.
    readonly property color glassBand: alpha(raised, light ? (1 + Config.bandGlass) / 2 : Config.bandGlass)
    // What lies over the screen when it steps back behind a part: dark in both looks.
    readonly property color veil: shade(glassSat, 0.05)
    // Over one full window it is denser: the page below may be white.
    readonly property color glassFull: alpha(raised, Math.max(glassBand.a, Config.glassSolid))
    // The filled part of a level that is not the chosen one.
    readonly property color glassLit: blend(glassBand, glassBright, light ? 0.18 : 0.28)
    readonly property color glassInk: ink
    readonly property color glassDim: shade(glassSat, light ? 0.26 : 0.84)
    readonly property color glassFaint: mix(glassDim, raised, 0.08)
    readonly property color glassBright: Qt.hsla(Math.max(0, accent.hslHue), Math.min(0.85, accent.hslSaturation * 1.5), light ? 0.3 : 0.76, 1)
    // As `selected`, but a bright accent (yellow, teal) makes it neither light nor loud: words read on it on any wallpaper.
    readonly property color container: mix(light ? raised : layer2, accent, light ? 0.3 : 0.42)
    readonly property color glassChosen: Qt.hsla(Math.max(0, container.hslHue), Math.min(light ? 0.4 : 0.32, container.hslSaturation), light ? Math.max(0.72, Math.min(0.8, container.hslLightness)) : Math.min(0.37, container.hslLightness), 1)

    readonly property color panel: alpha(layer1, Config.panelOpacity)
    readonly property color bar: alpha(raised, light ? (1 + Config.barOpacity) / 2 : Config.barOpacity)
    // Words straight on the wallpaper: light in both modes, with a shadow (widgets/Words.qml).
    readonly property color wallInk: shade(baseSat * 0.6, 0.96)
    readonly property color wallDim: shade(baseSat * 0.8, 0.86)
    readonly property color wallBright: Qt.hsla(Math.max(0, accent.hslHue), Math.min(0.85, accent.hslSaturation * 1.5), 0.76, 1)
    readonly property color barHover: alpha(mix(raised, glassInk, 0.14), Math.max(Config.barOpacity, 0.6))
}
