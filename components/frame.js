.pragma library
// Wallpaper framing. A frame is { x, y, zoom }: the center of the view in
// image coordinates (0..1) and how far it zooms in past a cover crop.

var maxZoom = 4;

function size(iw, ih, sw, sh, zoom) {
    var ia = iw / Math.max(1, ih), sa = sw / Math.max(1, sh);
    var z = Math.min(maxZoom, Math.max(1, zoom || 1));
    return [(ia > sa ? sa / ia : 1) / z, (ia > sa ? 1 : ia / sa) / z, z];
}

function within(v, lo, hi) {
    return Math.min(hi, Math.max(lo, v));
}

// The frame moved and zoomed only as far as the view stays inside the image.
function clamp(iw, ih, sw, sh, frame) {
    var f = frame || {}, s = size(iw, ih, sw, sh, f.zoom);
    return {
        x: within(f.x === undefined ? 0.5 : f.x, s[0] / 2, 1 - s[0] / 2),
        y: within(f.y === undefined ? 0.5 : f.y, s[1] / 2, 1 - s[1] / 2),
        zoom: s[2]
    };
}

// The part of the image the screen shows: [x, y, width, height] in texture coordinates.
function crop(iw, ih, sw, sh, frame) {
    var f = clamp(iw, ih, sw, sh, frame), s = size(iw, ih, sw, sh, f.zoom);
    return [f.x - s[0] / 2, f.y - s[1] / 2, s[0], s[1]];
}
