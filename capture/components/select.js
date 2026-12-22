.pragma library
// The selection rectangle { x, y, width, height } and how the pointer grabs it.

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

// The rectangle between two points, inside a w x h screen.
function between(x1, y1, x2, y2, w, h) {
    x1 = Math.max(0, Math.min(w, x1));
    x2 = Math.max(0, Math.min(w, x2));
    y1 = Math.max(0, Math.min(h, y1));
    y2 = Math.max(0, Math.min(h, y2));
    return { x: Math.min(x1, x2), y: Math.min(y1, y2), width: Math.abs(x2 - x1), height: Math.abs(y2 - y1) };
}

// r after the grabbed part moved by (dx, dy). A move keeps the size and stops at the screen
// edges; an edge dragged past the opposite one turns the rectangle over.
function drag(r, grab, dx, dy, w, h) {
    if (grab === "move")
        return {
            x: Math.max(0, Math.min(w - r.width, r.x + dx)),
            y: Math.max(0, Math.min(h - r.height, r.y + dy)),
            width: r.width,
            height: r.height
        };
    var has = function (edge) { return grab.indexOf(edge) !== -1; };
    return between(r.x + (has("l") ? dx : 0), r.y + (has("t") ? dy : 0),
        r.x + r.width + (has("r") ? dx : 0), r.y + r.height + (has("b") ? dy : 0), w, h);
}
