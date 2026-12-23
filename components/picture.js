.pragma library
// What the colours of a picture say: [{ count, hex }], as the thumbs helper counts them.

function rgb(hex) {
    return [1, 3, 5].map(i => parseInt(hex.substr(i, 2), 16) / 255);
}

// Hue in degrees, with the chroma, saturation and lightness (0..1).
function tone(hex) {
    const [r, g, b] = rgb(hex);
    const max = Math.max(r, g, b), min = Math.min(r, g, b), c = max - min, l = (max + min) / 2;
    const h = !c ? 0 : max === r ? (g - b) / c + 6 : max === g ? (b - r) / c + 2 : (r - g) / c + 4;
    return { hue: h * 60 % 360, chroma: c, light: l, sat: c ? c / (1 - Math.abs(2 * l - 1)) : 0 };
}

// The colour families of the picker's squares, each with the hue it ends at.
const families = [["red", "#e0525a", 18], ["orange", "#e59842", 60], ["green", "#5fae52", 165], ["blue", "#3f8fd0", 255], ["pink", "#c463b0", 330], ["grey", "#8b8b90", 0]];

// The family most of the colour in a picture belongs to; grey without much colour.
function family(colors) {
    const sums = families.map(() => 0);
    let all = 0, chroma = 0;
    for (const c of colors) {
        const t = tone(c.hex);
        const i = t.hue >= 330 ? 0 : families.findIndex(f => t.hue < f[2]);
        sums[i] += c.count * t.chroma * t.chroma;
        all += c.count;
        chroma += c.count * t.chroma;
    }
    return !all || chroma / all < 0.07 ? families.length - 1 : sums.indexOf(Math.max(...sums));
}

// Up to four colours of a picture that can lead the palette, the best first, no two alike.
function leads(colors) {
    const all = colors.reduce((n, c) => n + c.count, 0);
    const score = c => {
        const t = tone(c.hex);
        return c.count / all * (0.05 + t.chroma * t.chroma) * (1 - Math.abs(t.light - 0.5));
    };
    // Near-black and grey give no hue to lead with, unless there is nothing else.
    const able = colors.filter(c => tone(c.hex).chroma > 0.12);
    const picked = [];
    for (const c of (able.length ? able : colors.slice(0, 1)).sort((a, b) => score(b) - score(a))) {
        const t = tone(c.hex);
        const alike = p => {
            const u = tone(p), d = Math.abs(t.hue - u.hue);
            return Math.min(d, 360 - d) < 28;
        };
        if (picked.length < 4 && !picked.some(alike))
            picked.push(c.hex);
    }
    return picked;
}

// The colour of the list that a chosen one stands for: a small picture that is built again counts them a shade
// apart. Without a chosen one the first.
function nearest(leads, hex) {
    const far = c => rgb(c).reduce((n, v, i) => n + Math.abs(v - rgb(hex)[i]), 0);
    return (hex ? leads.slice().sort((a, b) => far(a) - far(b)) : leads)[0] ?? "";
}
