#version 440
#extension GL_GOOGLE_include_directive : require
#include "effect.glsl"
// Rain: thin streaks in three depths, the far ones shorter, slower and closer together. More of it with the level.
float streaks(vec2 p, float wide, float tall, float speed, float seed, float part) {
    p.x += p.y * 0.1;
    float c = floor(p.x / wide), r = hash(vec2(c, seed));
    float y = (p.y - time * speed * (0.85 + 0.3 * r)) / tall + r * 61.0;
    float n = floor(y), f = fract(y);
    vec2 id = vec2(c, n + seed * 7.0);
    float off = (fract(p.x / wide) - 0.2 - 0.6 * hash(id + 5.3)) * wide;
    return step(hash(id), part) * smoothstep(1.3, 0.2, abs(off)) * smoothstep(0.35, 0.97, f) * smoothstep(1.0, 0.985, f);
}
void main() {
    vec2 p0 = plane(0.0), p1 = plane(1.0), p2 = plane(2.0);
    vec3 s = seen();
    float part = amount * (0.35 + 0.5 * level);
    float a = s.x * 0.5 * streaks(p0, 46.0, 420.0, 1900.0, 1.0, part * 0.7);
    a += s.y * 0.4 * (streaks(p1, 26.0, 260.0, 1350.0, 2.0, part) + streaks(p1 + 13.0, 31.0, 300.0, 1500.0, 3.0, part));
    a += s.z * 0.28 * (streaks(p2, 13.0, 150.0, 900.0, 4.0, part) + streaks(p2 + 7.0, 15.0, 170.0, 1000.0, 5.0, part));
    show(mix(vec3(0.86, 0.91, 1.0), tint.rgb, 0.15), a);
}
