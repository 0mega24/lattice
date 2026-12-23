.pragma library
// Where the words of a selection stand. The actions and the facts (size, options) go to its two sides; to one side
// together when only one has room; else all in one row below it, above it, or inside at its bottom.
// `sel` is the part of the selection on this screen (w by h); `acts`, `facts` and `row` are { width, height }.
function stand(sel, w, h, acts, facts, row, gap, edge) {
    var end = sel.x + sel.width, foot = sel.y + sel.height;
    var before = sel.x - gap - edge, after = w - end - gap - edge;
    var hold = function (v, size, all) { return Math.round(Math.max(edge, Math.min(all - edge - size, v))); };
    var beside = function (block, left) {
        return { x: Math.round(left ? sel.x - gap - block.width : end + gap), y: hold(sel.y, block.height, h), left: left };
    };
    var way = function (kind, a, f) { return { kind: kind, acts: a, facts: f }; };
    if (Math.max(acts.height, facts.height) <= h - 2 * edge) {
        if (before >= acts.width && after >= facts.width)
            return way("sides", beside(acts, true), beside(facts, false));
        if (after >= acts.width && before >= facts.width)
            return way("sides", beside(acts, false), beside(facts, true));
    }
    var both = { width: Math.max(acts.width, facts.width), height: acts.height + gap + facts.height };
    if (Math.max(before, after) >= both.width && both.height <= h - 2 * edge) {
        var left = before > after, y = hold(sel.y, both.height, h);
        var a = beside(acts, left), f = beside(facts, left);
        a.y = y;
        f.y = y + acts.height + gap;
        return way("side", a, f);
    }
    var x = hold(sel.x + sel.width / 2 - row.width / 2, row.width, w);
    var kind = "inside", top = Math.min(foot, h) - edge - row.height;
    if (h - foot - gap - edge >= row.height) {
        kind = "below";
        top = foot + gap;
    } else if (sel.y - gap - edge >= row.height) {
        kind = "above";
        top = sel.y - gap - row.height;
    }
    top = hold(top, row.height, h);
    return way(kind, { x: x, y: top, left: false }, { x: x + row.width - facts.width, y: top, left: false });
}
