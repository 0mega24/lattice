// The distance to a piece `body` large whose upper and lower edge are slanted (how far the right end is above the
// left end), with round corners: below 0 inside. Included by piece.frag and picture.frag.
void side(vec2 p, vec2 a, vec2 b, inout float d, inout float s) {
    vec2 e = b - a, w = p - a;
    vec2 near = w - e * clamp(dot(w, e) / max(dot(e, e), 0.0001), 0.0, 1.0);
    d = min(d, dot(near, near));
    bool low = p.y >= a.y, high = p.y < b.y, left = e.x * w.y > e.y * w.x;
    if ((low && high && left) || (!low && !high && !left))
        s = -s;
}
float quad(vec2 p, vec2 body, float upper, float lower, float radius) {
    // The thin end of a wedge has no room for a large corner.
    float r = clamp(0.5 * min(body.x, body.y - 0.5 * abs(upper - lower)) - 0.5, 0.0, radius);
    vec2 m = vec2(upper, lower) / body.x;
    vec2 in_ = r * sqrt(1.0 + m * m);
    float x = 0.5 * body.x - r;
    float t = -0.5 * body.y + in_.x, b = 0.5 * body.y - in_.y;
    vec2 v0 = vec2(-x, t + m.x * x), v1 = vec2(x, t - m.x * x), v2 = vec2(x, b - m.y * x), v3 = vec2(-x, b + m.y * x);
    float d = dot(p - v0, p - v0), s = 1.0;
    side(p, v0, v3, d, s);
    side(p, v1, v0, d, s);
    side(p, v2, v1, d, s);
    side(p, v3, v2, d, s);
    return s * sqrt(d) - r;
}
