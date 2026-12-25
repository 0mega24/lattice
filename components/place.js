.pragma library
// Where the big clock goes behind a wallpaper's subject. `grid` is what the screen shows as cells,
// 1 on the subject: { w, h, on }. The text is `aspect` times as wide as it is high, sizes and places
// are parts of the screen. A good place has some of the digits behind the subject, none of them
// hidden, high up and near the middle. null: the subject meets no place like that.

// The share of the subject in a box, from a table of sums.
function shares(grid) {
    var w = grid.w, h = grid.h, sum = new Array((w + 1) * (h + 1)).fill(0);
    for (var y = 0; y < h; y++)
        for (var x = 0; x < w; x++)
            sum[(y + 1) * (w + 1) + x + 1] = grid.on[y * w + x] + sum[y * (w + 1) + x + 1] + sum[(y + 1) * (w + 1) + x] - sum[y * (w + 1) + x];
    return function (x0, y0, x1, y1) {
        var a = Math.round(x0 * w), b = Math.round(y0 * h), c = Math.max(a + 1, Math.round(x1 * w)), d = Math.max(b + 1, Math.round(y1 * h));
        c = Math.min(w, c);
        d = Math.min(h, d);
        return (sum[d * (w + 1) + c] - sum[b * (w + 1) + c] - sum[d * (w + 1) + a] + sum[b * (w + 1) + a]) / Math.max(1, (c - a) * (d - b));
    };
}

// `cover` is the share of the digits that may go behind the subject, `size` the height to aim for.
function best(grid, aspect, ratio, cover, size) {
    var share = shares(grid), found = null, top = -Infinity;
    // The two digits before and after the colon.
    var digits = [[0, 0.22], [0.23, 0.45], [0.55, 0.77], [0.78, 1]];
    for (var k = 0; k < 5; k++) {
        var h = size * (1 - k * 0.1), w = h * aspect / ratio;
        if (w > 0.9)
            continue;
        for (var cy = 0.09 + h / 2; cy + h / 2 < 0.74; cy += 0.02) {
            for (var cx = 0.04 + w / 2; cx + w / 2 < 0.96; cx += 0.02) {
                var x = cx - w / 2, y = cy - h / 2;
                var hidden = digits.map(d => share(x + d[0] * w, y, x + d[1] * w, y + h));
                var worst = Math.max.apply(null, hidden), mean = hidden.reduce((a, v) => a + v, 0) / 4;
                if (mean < 0.03 || mean > cover || worst > Math.min(0.62, cover * 2))
                    continue;
                var score = -Math.abs(mean - cover * 0.55) * 1.6 - Math.abs(cy - 0.36) * 0.7 - Math.abs(cx - 0.5) * 0.35 - k * 0.05;
                if (score > top) {
                    top = score;
                    found = {
                        x: cx,
                        y: cy,
                        size: h
                    };
                }
            }
        }
    }
    return found;
}

// How much of a box a layer covers, or -1 where that would hide too much to read: more than `limit` in all, or more than a trace of the
// middle. `side` is how wide the left and the right side are that may be hidden, as parts of the box.
function cover(share, x, y, w, h, limit, side) {
    var all = share(x, y, x + w, y + h);
    if (all > limit || all > 0 && share(x + side[0] * w, y, x + (1 - side[1]) * w, y + h) > limit * (side[0] + side[1]))
        return -1;
    return all;
}

// The layer that something goes behind by its place: the one that covers most of `box` (parts of the screen), but no more than `limit`,
// and of two alike the nearer one. "" is in front. `covers` is by layer, from near to far: see shares().
function behind(covers, box, limit, side) {
    var found = "", most = 0.02;
    for (var name in covers) {
        var part = cover(covers[name], box.x, box.y, box.w, box.h, limit, side);
        if (part > most * 1.25) {
            most = part;
            found = name;
        }
    }
    return found;
}

// The nearest place where a layer covers a good part of `box`, about half of `limit`, or null. `taken` are boxes to keep clear of,
// `room` is where it may be, `gap` the air between two, all in pixels of the screen `w` by `h`.
function seek(covers, box, limit, side, taken, room, gap, w, h) {
    var found = null, least = Infinity, step = Math.max(8, w / 96);
    var free = (x, y) => !taken.some(t => x < t.x + t.w + gap && t.x < x + box.w + gap && y < t.y + t.h + gap && t.y < y + box.h + gap);
    for (var y = room.y; y <= room.y + room.h - box.h; y += step) {
        for (var x = room.x; x <= room.x + room.w - box.w; x += step) {
            var far = Math.hypot(x - box.x, y - box.y) / h;
            if (far >= least)
                continue;
            for (var name in covers) {
                var part = cover(covers[name], x / w, y / h, box.w / w, box.h / h, limit, side);
                if (part < limit * 0.3)
                    continue;
                var cost = far + Math.abs(part - limit * 0.6) / limit * 0.12;
                if (cost < least && free(x, y)) {
                    least = cost;
                    found = { x: Math.round(x), y: Math.round(y), layer: name };
                }
            }
        }
    }
    return found;
}
