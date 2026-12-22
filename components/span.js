.pragma library

// One wallforge picture across all enabled screens. Shale positions are logical, so
// the picture is laid out in logical space times the largest scale: the densest
// screen gets its native pixels and a shape keeps one size across screens.
// The primary screen keeps the real wallpaper, so it is left out.
// Returns { names, specs } in the same order (wallforge writes wall-1, wall-2, ...),
// or null when fewer than two screens are on.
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
        names: boxes.map(b => b.name),
        specs: boxes.map(b => `${Math.round(b.w * s)}x${Math.round(b.h * s)}+${Math.round((b.x - x0) * s)}+${Math.round((b.y - y0) * s)}`)
    };
}

// The wallpaper's main colours from gowall's candidates, most common first.
function colours(candidates, count) {
    return (candidates || []).slice().sort((a, b) => b.share - a.share).slice(0, count).map(c => c.hex.replace("#", ""));
}

// The wallforge styles a span picks from at random; halftone also picks its dot shape.
const STYLES = [["-t", "voronoi"], ["-t", "hexagons"], ["-t", "cubes"], ["-t", "halftone", "--shape", "random"], ["-t", "lowpoly"]];
function style(r) {
    return STYLES[Math.min(STYLES.length - 1, Math.floor(r * STYLES.length))];
}
