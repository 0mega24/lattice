.pragma library
// Keeps things on a screen off each other. A box is { x, y, w, h }.

function meets(a, b, gap) {
    return a.x < b.x + b.w + gap && a.x + a.w + gap > b.x && a.y < b.y + b.h + gap && a.y + a.h + gap > b.y;
}

// The free place for `box` nearest to where it is, inside `room` and `gap` away from each of `taken`: { x, y }. No place: where it is.
function apart(box, taken, room, gap) {
    const free = (x, y) => !taken.some(t => meets({ x, y, w: box.w, h: box.h }, t, gap - 0.5));
    if (free(box.x, box.y))
        return { x: box.x, y: box.y };
    // The nearest one touches something on each side it was moved along.
    const xs = [box.x], ys = [box.y];
    for (const t of taken) {
        xs.push(t.x - box.w - gap, t.x + t.w + gap);
        ys.push(t.y - box.h - gap, t.y + t.h + gap);
    }
    let best = null, least = Infinity;
    for (const x of xs)
        for (const y of ys) {
            if (x < room.x || y < room.y || x + box.w > room.x + room.w || y + box.h > room.y + room.h)
                continue;
            const far = Math.hypot(x - box.x, y - box.y);
            if (far < least && free(x, y)) {
                least = far;
                best = { x, y };
            }
        }
    return best ?? { x: box.x, y: box.y };
}
