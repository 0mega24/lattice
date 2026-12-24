.pragma library
// A band of pieces beside each other from one side of a screen to the other: one is open, the others are folded and get narrower
// the further they are from it.

// `wide` is what the open one wants, `least` what a folded one needs, `past` how far the band goes on past the screen at both ends.
// `used` says for each piece whether something is in it: where there is little room, the empty ones leave theirs to the others.
// Gives {x, w} of each. A band that is wider than the screen shows the part around the open one.
function lay(used, at, screen, wide, least, gap, past) {
    const n = used.length;
    if (n === 1)
        return [{ x: -past, w: screen + 2 * past }];
    const gaps = (n - 1) * gap;
    const asked = Math.max(0.4 * screen, Math.min(wide, screen - gaps - (n - 1) * least));
    const rest = Math.max(0, screen - gaps - asked - (n - 1) * least);
    const crowded = rest / (n - 1) < least;
    const share = used.map((u, i) => i === at || crowded && !u ? 0 : Math.pow(0.92, Math.abs(i - at) - 1));
    const sum = share.reduce((a, b) => a + b, 0);
    const widths = share.map((s, i) => i === at ? 0 : Math.min(0.3 * screen, least + (sum ? rest * s / sum : 0)));
    widths[at] = Math.max(asked, screen - gaps - widths.reduce((a, b) => a + b, 0));
    const found = [];
    let x = 0;
    for (const w of widths) {
        found.push({ x, w });
        x += w + gap;
    }
    const all = x - gap, middle = found[at].x + found[at].w / 2;
    const shift = Math.min(0, Math.max(screen - all, screen / 2 - middle));
    for (const p of found)
        p.x += shift;
    found[0].x -= past;
    found[0].w += past;
    found[n - 1].w += past;
    return found;
}

// Which piece is at `x`, -1 for none.
function hit(places, x) {
    return places.findIndex(p => x >= p.x && x <= p.x + p.w);
}
