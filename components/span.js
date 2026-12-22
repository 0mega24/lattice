.pragma library

// One wallforge picture across all enabled screens, in logical pixels: Shale positions are
// logical, a shape keeps one size across screens, and the wallpaper decodes at that size.
// The primary screen shows the real wallpaper, and its part of the picture only at the edges.
function screens(outputs) {
    return (outputs || []).filter(o => o.enabled && o.width > 0 && o.height > 0).map(o => {
        const turned = o.transform % 2 === 1; // 90 and 270 (also flipped) swap the sides
        const w = (turned ? o.height : o.width) / (o.scale || 1);
        const h = (turned ? o.width : o.height) / (o.scale || 1);
        return { name: o.connector, x: o.x, y: o.y, w, h };
    });
}

// Returns { names, specs, center } with names and specs in the same order (wallforge writes
// wall-1, wall-2, ...) and the width and height of the whole picture, or null when fewer than
// two screens are on. The centre is halfway between the primary and the largest other screen.
function monitors(outputs, primary) {
    const boxes = screens(outputs);
    const main = boxes.find(b => b.name === primary);
    if (boxes.length < 2 || !main)
        return null;
    const other = boxes.filter(b => b !== main).sort((a, b) => b.w * b.h - a.w * a.h)[0];
    const x0 = Math.min(...boxes.map(b => b.x));
    const y0 = Math.min(...boxes.map(b => b.y));
    const width = Math.max(...boxes.map(b => b.x + b.w)) - x0;
    const height = Math.max(...boxes.map(b => b.y + b.h)) - y0;
    const cx = (main.x + main.w / 2 + other.x + other.w / 2) / 2 - x0;
    const cy = (main.y + main.h / 2 + other.y + other.h / 2) / 2 - y0;
    return {
        width: Math.round(width),
        height: Math.round(height),
        names: boxes.map(b => b.name),
        specs: boxes.map(b => `${Math.round(b.w)}x${Math.round(b.h)}+${Math.round(b.x - x0)}+${Math.round(b.y - y0)}`),
        center: (100 * cx / width).toFixed(2) + "," + (100 * cy / height).toFixed(2)
    };
}

// The sides of the primary that touch another screen, as [left, top, right, bottom], 1 or 0:
// there the real wallpaper fades into the picture.
function edges(outputs, primary) {
    const boxes = screens(outputs);
    const m = boxes.find(b => b.name === primary);
    if (!m)
        return [0, 0, 0, 0];
    const near = (a, b) => Math.abs(a - b) < 2; // positions round at fractional scales
    const beside = b => b.y < m.y + m.h && b.y + b.h > m.y;
    const stacked = b => b.x < m.x + m.w && b.x + b.w > m.x;
    const touches = test => boxes.some(b => b !== m && test(b)) ? 1 : 0;
    return [touches(b => near(b.x + b.w, m.x) && beside(b)), touches(b => near(b.y + b.h, m.y) && stacked(b)), touches(b => near(b.x, m.x + m.w) && beside(b)), touches(b => near(b.y, m.y + m.h) && stacked(b))];
}

// The wallpaper's main colours from gowall's candidates, most common first.
function colours(candidates, count) {
    return (candidates || []).slice().sort((a, b) => b.share - a.share).slice(0, count).map(c => c.hex.replace("#", ""));
}

// The wallforge look of a span. wallforge counts cells along the long side and takes
// blur as a percentage of the short side; both come from pixel sizes here, so a span
// over one screen looks like a span over three. The grain is drawn by shaders/span.frag:
// in the file it takes most of the render time.
function look(width, height) {
    const cell = 80, blur = 3;
    return ["-t", "lowpoly", "--density", String(Math.round(Math.max(width, height) / cell)), "--blur", (100 * blur / Math.min(width, height)).toFixed(2)];
}
