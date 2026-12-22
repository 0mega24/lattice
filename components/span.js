.pragma library

// The enabled screens in one picture, in logical pixels: Shale positions are logical, so a
// shape keeps one size across screens. For scripts/spans, which draws the picture of the side
// screens around the primary's wallpaper: { width, height, primary, screens, names }, with
// boxes as [x, y, width, height] and `names` in the order of `screens`. Null when fewer than
// two screens are on.
function layout(outputs, primary) {
    const boxes = (outputs || []).filter(o => o.enabled && o.width > 0 && o.height > 0).map(o => {
        const turned = o.transform % 2 === 1; // 90 and 270 (also flipped) swap the sides
        const w = (turned ? o.height : o.width) / (o.scale || 1);
        const h = (turned ? o.width : o.height) / (o.scale || 1);
        return { name: o.connector, x: o.x, y: o.y, w, h };
    });
    const main = boxes.find(b => b.name === primary);
    if (boxes.length < 2 || !main)
        return null;
    const x0 = Math.min(...boxes.map(b => b.x));
    const y0 = Math.min(...boxes.map(b => b.y));
    const box = b => [Math.round(b.x - x0), Math.round(b.y - y0), Math.round(b.w), Math.round(b.h)];
    const side = boxes.filter(b => b !== main);
    const all = boxes.map(box);
    return {
        width: Math.max(...all.map(b => b[0] + b[2])),
        height: Math.max(...all.map(b => b[1] + b[3])),
        primary: box(main),
        screens: side.map(box),
        names: side.map(b => b.name)
    };
}
