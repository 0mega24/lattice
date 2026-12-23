.pragma library
// The selection rectangle { x, y, width, height } and how the pointer grabs it. An `area` is the
// rectangle it must stay in: all screens for a picture, one screen for a recording.

// The part of r under (x, y): "move" inside, the edges ("l", "r", "t", "b", or a corner such
// as "tl") within `near` px of them, "" outside.
function grabAt(r, x, y, near) {
    if (!r || x < r.x - near || x > r.x + r.width + near || y < r.y - near || y > r.y + r.height + near)
        return "";
    var top = Math.abs(y - r.y), bottom = Math.abs(y - r.y - r.height);
    var left = Math.abs(x - r.x), right = Math.abs(x - r.x - r.width);
    var g = Math.min(top, bottom) > near ? "" : top < bottom ? "t" : "b";
    g += Math.min(left, right) > near ? "" : left < right ? "l" : "r";
    return g || "move";
}

// The smallest rectangle around all the given ones.
function around(rects) {
    var x = Math.min.apply(null, rects.map(function (r) { return r.x; }));
    var y = Math.min.apply(null, rects.map(function (r) { return r.y; }));
    return {
        x: x,
        y: y,
        width: Math.max.apply(null, rects.map(function (r) { return r.x + r.width; })) - x,
        height: Math.max.apply(null, rects.map(function (r) { return r.y + r.height; })) - y
    };
}

// The part of r inside the area, or null.
function clip(r, area) {
    var x = Math.max(r.x, area.x), y = Math.max(r.y, area.y);
    var width = Math.min(r.x + r.width, area.x + area.width) - x;
    var height = Math.min(r.y + r.height, area.y + area.height) - y;
    return width > 0 && height > 0 ? { x: x, y: y, width: width, height: height } : null;
}

// r cut down to the screen that holds most of it, or null when no screen has any of it.
function oneScreen(r, screens) {
    return screens.map(function (s) { return clip(r, s); }).reduce(function (best, part) {
        return part && (!best || part.width * part.height > best.width * best.height) ? part : best;
    }, null);
}

// The rectangle between two points, inside the area.
function between(x1, y1, x2, y2, area) {
    x1 = Math.max(area.x, Math.min(area.x + area.width, x1));
    x2 = Math.max(area.x, Math.min(area.x + area.width, x2));
    y1 = Math.max(area.y, Math.min(area.y + area.height, y1));
    y2 = Math.max(area.y, Math.min(area.y + area.height, y2));
    return { x: Math.min(x1, x2), y: Math.min(y1, y2), width: Math.abs(x2 - x1), height: Math.abs(y2 - y1) };
}

// r after the grabbed part moved by (dx, dy). A move keeps the size and stops at the area's
// edges; an edge dragged past the opposite one turns the rectangle over.
function drag(r, grab, dx, dy, area) {
    if (grab === "move")
        return {
            x: Math.max(area.x, Math.min(area.x + area.width - r.width, r.x + dx)),
            y: Math.max(area.y, Math.min(area.y + area.height - r.height, r.y + dy)),
            width: r.width,
            height: r.height
        };
    var has = function (edge) { return grab.indexOf(edge) !== -1; };
    return between(r.x + (has("l") ? dx : 0), r.y + (has("t") ? dy : 0),
        r.x + r.width + (has("r") ? dx : 0), r.y + r.height + (has("b") ? dy : 0), area);
}

// How far a drag may go so that the shape stays: a square for a new rectangle, else the shape r had. Only a corner
// changes both sides. `from` is where the drag began.
function keep(r, grab, from, dx, dy, area) {
    if (grab !== "new" && grab.length !== 2)
        return { x: dx, y: dy };
    if (grab === "new" || !r || !r.width || !r.height)
        r = { x: from.x, y: from.y, width: 0, height: 0 };
    var ratio = r.width ? r.height / r.width : 1;
    var right = grab === "new" ? dx >= 0 : grab[1] === "r", down = grab === "new" ? dy >= 0 : grab[0] === "b";
    var grow = Math.max(right ? dx : -dx, (down ? dy : -dy) / ratio, 1 - r.width);
    grow = Math.min(grow, right ? area.x + area.width - r.x - r.width : r.x - area.x,
        (down ? area.y + area.height - r.y - r.height : r.y - area.y) / ratio);
    return { x: right ? grow : -grow, y: (down ? grow : -grow) * ratio };
}

// The screen that has most of r.
function home(r, screens) {
    var size = function (s) { var c = clip(r, s); return c ? c.width * c.height : 0; };
    return screens.reduce(function (best, s) { return size(s) > size(best) ? s : best; }, screens[0]);
}
