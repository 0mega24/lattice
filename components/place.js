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
