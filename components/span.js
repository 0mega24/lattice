.pragma library

// One wallforge picture across all enabled screens. Shale positions are logical, so
// the picture is laid out in logical space times the largest scale: the densest
// screen gets its native pixels and a shape keeps one size across screens.
// The primary screen keeps the real wallpaper, so it is left out.
// Returns { names, specs } in the same order (wallforge writes wall-1, wall-2, ...)
// with the width and height of the whole picture, or null when fewer than two screens are on.
function monitors(outputs, primary) {
    const on = (outputs || []).filter(o => o.enabled && o.width > 0 && o.height > 0);
    if (on.length < 2)
        return null;
    const s = Math.max(...on.map(o => o.scale || 1));
    const boxes = on.filter(o => o.connector !== primary).map(o => {
        const turned = o.transform % 2 === 1; // 90 and 270 (also flipped) swap the sides
        const w = (turned ? o.height : o.width) / (o.scale || 1);
        const h = (turned ? o.width : o.height) / (o.scale || 1);
        return { name: o.connector, x: o.x, y: o.y, w, h };
    });
    const x0 = Math.min(...boxes.map(b => b.x));
    const y0 = Math.min(...boxes.map(b => b.y));
    return {
        width: Math.round((Math.max(...boxes.map(b => b.x + b.w)) - x0) * s),
        height: Math.round((Math.max(...boxes.map(b => b.y + b.h)) - y0) * s),
        names: boxes.map(b => b.name),
        specs: boxes.map(b => `${Math.round(b.w * s)}x${Math.round(b.h * s)}+${Math.round((b.x - x0) * s)}+${Math.round((b.y - y0) * s)}`)
    };
}

// The wallpaper's main colours from gowall's candidates, most common first.
function colours(candidates, count) {
    return (candidates || []).slice().sort((a, b) => b.share - a.share).slice(0, count).map(c => c.hex.replace("#", ""));
}

// The wallforge look of a span. wallforge counts cells along the long side and takes
// blur as a percentage of the short side; both come from pixel sizes here, so a span
// over one screen looks like a span over three.
function look(width, height) {
    const cell = 140, blur = 11;
    return ["-t", "lowpoly", "--density", String(Math.round(Math.max(width, height) / cell)), "--blur", (100 * blur / Math.min(width, height)).toFixed(2), "--grain", "0.45"];
}
