pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Every colour comes from the wallpaper (gowall, see Wallpapers.qml): layers
// take the base tone's hue, the accent takes the seed. Only red, green and
// yellow are fixed, so their meaning holds on any wallpaper.
Singleton {
    id: root
    readonly property bool light: Config.mode === "light"
    readonly property color seed: light ? Store.seedLight : Store.seedColor
    readonly property color base: Store.baseColor

    // A grey base has no hue (hslHue is -1): keep the layers neutral then.
    readonly property bool baseNeutral: base.hslHue < 0 || base.hslSaturation < 0.03
    readonly property real baseHue: Math.max(0, base.hslHue)
    readonly property real baseSat: Math.min(0.4, Math.max(0.08, base.hslSaturation * 1.6))
    function shade(s, l) {
        return Qt.hsla(baseHue, baseNeutral ? 0 : Math.min(1, s), l, 1);
    }
    // The accent keeps the character of the wallpaper's own colour: it is lifted only until it reads on
    // the panels, a dull colour gains some strength and a grey stays grey.
    function accentFor(c) {
        const grey = c.hslHue < 0 || c.hslSaturation < 0.12;
        if (light)
            return Qt.hsla(Math.max(0, c.hslHue), grey ? 0.08 : Math.min(0.75, Math.max(0.3, c.hslSaturation)), Math.min(0.48, Math.max(0.36, c.hslLightness)), 1);
        const s = grey ? 0.12 : Math.min(0.8, Math.max(0.48, c.hslSaturation * 1.15));
        let l = Math.min(0.8, Math.max(0.62, c.hslLightness));
        while (l < 0.8 && luminance(Qt.hsla(Math.max(0, c.hslHue), s, l, 1)) < 0.3)
            l += 0.01;
        return Qt.hsla(Math.max(0, c.hslHue), s, l, 1);
    }
    // Relative luminance: 0.3 is a contrast of about 6 on the dark panels.
    function luminance(c) {
        const f = v => v <= 0.04 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
    }
    function mix(a, b, t) {
        return Qt.rgba(a.r * (1 - t) + b.r * t, a.g * (1 - t) + b.g * t, a.b * (1 - t) + b.b * t, 1);
    }
    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // Carbon layers: the ground, then flat steps of the same tone.
    readonly property color ground: light ? shade(baseSat * 1.3, 0.955) : shade(baseSat * 1.1, 0.085)
    readonly property color layer1: light ? shade(baseSat, 0.99) : shade(baseSat, 0.12)
    // Layers 2 and 3 are tints, not paint: cards, fields and chips let the
    // panel's blur show through, like the panel lets the wallpaper through.
    readonly property color layer2: light ? alpha(shade(baseSat * 1.1, 0.86), 0.5) : alpha(shade(baseSat * 0.95, 0.22), 0.5)
    readonly property color layer3: light ? alpha(shade(baseSat * 1.1, 0.8), 0.6) : alpha(shade(baseSat * 0.95, 0.28), 0.6)
    readonly property color rule: light ? shade(baseSat * 0.8, 0.84) : shade(baseSat * 0.9, 0.2)
    readonly property color ink: light ? shade(baseSat, 0.14) : shade(baseSat * 0.6, 0.92)
    readonly property color dim: light ? shade(baseSat * 0.6, 0.42) : shade(baseSat * 0.8, 0.7)
    readonly property color faint: light ? shade(baseSat * 0.5, 0.6) : shade(baseSat * 0.6, 0.5)
    readonly property color accent: accentFor(seed)
    readonly property color onAccent: light ? "#ffffff" : Qt.hsla(Math.max(0, seed.hslHue), 0.5, 0.15, 1)
    // Selected rows: a tonal fill between the layer and the accent.
    readonly property color selected: alpha(mix(layer2, accent, light ? 0.3 : 0.32), 0.6)

    readonly property color red: light ? "#a52c50" : redOnDark
    readonly property color green: light ? "#416c51" : "#b4c6a7"
    readonly property color yellow: light ? "#8a6a1a" : yellowOnDark
    // For marks on the wallpaper over a dark ground, in both modes.
    readonly property color redOnDark: "#ffa0b6"
    readonly property color yellowOnDark: "#ecd39a"

    readonly property color panel: alpha(layer1, Config.panelOpacity)
    readonly property color bar: alpha(layer1, Config.barOpacity)
    readonly property color barHover: alpha(layer2, Math.max(Config.barOpacity, 0.6))
}
