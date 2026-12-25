#version 440
#extension GL_GOOGLE_include_directive : require
#include "effect.glsl"
// Snow: soft flakes in three depths that sway as they fall.
float flakes(vec2 p, float cell, float size, float speed, float seed, float part) {
    p.y -= time * speed;
    p.x += sin(time * 0.35 + seed) * cell * 0.3 + time * speed * 0.12;
    vec2 id = floor(p / cell), f = p - (id + 0.5) * cell;
    float r = hash(id + seed * 17.0), q = hash(id + seed * 29.0 + 3.1);
    f -= (vec2(r, q) - 0.5) * cell * 0.5 + vec2(sin(time * (0.5 + r) + q * 6.28), 0.0) * cell * 0.12;
    float big = size * (0.55 + 0.45 * q);
    return step(fract(r * 7.7 + q), part) * smoothstep(big, big * 0.25, length(f));
}
void main() {
    vec2 p0 = plane(0.0), p1 = plane(1.0), p2 = plane(2.0);
    vec3 s = seen();
    float part = amount * (0.55 + 0.45 * level);
    float a = s.x * 0.75 * flakes(p0, 210.0, 9.0, 95.0, 1.0, part * 0.8);
    a += s.y * 0.8 * (flakes(p1, 96.0, 4.6, 62.0, 2.0, part) + flakes(p1 + 40.0, 120.0, 5.4, 74.0, 3.0, part));
    a += s.z * 0.65 * (flakes(p2, 44.0, 2.4, 34.0, 4.0, part) + flakes(p2 + 20.0, 54.0, 2.8, 42.0, 5.0, part));
    show(vec3(0.97, 0.98, 1.0), a);
}
