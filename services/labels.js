.pragma library
// Where the window labels go: each at the centre of its window, or at the nearest free place to it, so the
// windows of a monocle subspace, which share one box, get a column of labels.

// `monitors` and `windows` as in Shale.qml. Gives {id, screen, x, y} per window, in global coordinates and
// in reading order: screens, then columns, from the left.
function place(monitors, windows, width, height, gap) {
    const labels = [];
    for (const screen of Object.values(monitors).filter(s => s.in_use).sort((a, b) => a.box.x - b.box.x || a.box.y - b.box.y)) {
        const area = screen.area, taken = [];
        const free = at => !taken.some(o => Math.abs(o.x - at.x) < width + gap && Math.abs(o.y - at.y) < height + gap);
        // The front window has the first choice. A scratchpad window hides when the labels take the keyboard,
        // and no `node` command reaches it. A window behind a fullscreen one stays there when it gets the focus.
        const full = screen.stack.findIndex(id => windows[id].fullscreen);
        const reachable = full < 0 ? screen.stack : screen.stack.slice(0, full + 1);
        for (const id of reachable.filter(id => windows[id].state !== "scratchpad")) {
            const box = windows[id].box;
            const first = {
                x: within(box.x + (box.width - width) / 2, area.x, area.width - width),
                y: within(box.y + (box.height - height) / 2, area.y, area.height - height)
            };
            const at = around(first, area, width, height, gap).find(free) ?? first;
            taken.push(at);
            labels.push(Object.assign({
                id,
                screen: screen.connector
            }, at));
        }
        const mine = labels.splice(labels.length - taken.length);
        labels.push(...mine.sort((a, b) => a.x - b.x || a.y - b.y));
    }
    return labels;
}

function within(value, start, room) {
    return Math.round(Math.max(start, Math.min(value, start + room)));
}

// A grid of places through `first` that fills the area, the nearest one first.
function around(first, area, width, height, gap) {
    const places = [], w = width + gap, h = height + gap;
    for (let x = first.x - Math.floor((first.x - area.x) / w) * w; x + width <= area.x + area.width; x += w) {
        for (let y = first.y - Math.floor((first.y - area.y) / h) * h; y + height <= area.y + area.height; y += h)
            places.push({
                x,
                y
            });
    }
    const far = at => Math.hypot(at.x - first.x, at.y - first.y);
    return places.sort((a, b) => far(a) - far(b));
}

// A title beside the name of its program. Programs put a sign of what they do before it, and their own name at its end: neither says
// anything there. Empty when nothing else is left.
function bare(title, name) {
    let words = title.replace(/^[\u2000-\u2bff*·\s]+/, "").trim();
    const own = name.toLowerCase(), end = words.match(/\s+[-–—|]\s+([^-–—|]+)$/);
    if (own && end && end[1].toLowerCase().endsWith(own))
        words = words.slice(0, end.index);
    return words.toLowerCase() === own ? "" : words;
}
