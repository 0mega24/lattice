#version 440
#extension GL_GOOGLE_include_directive : require
#include "effect.glsl"
// Motes: small lights in the accent that wander and glow by turns, brighter with the level.
float lights(vec2 p, float cell, float size, float seed, float part) {
    p += vec2(time * 5.0, -time * 7.0) * (0.5 + 0.2 * seed);
    vec2 id = floor(p / cell);
    float r = hash(id + seed * 13.0), q = hash(id + seed * 31.0 + 1.7);
    vec2 way = vec2(sin(time * (0.2 + 0.25 * r) + q * 6.28), cos(time * (0.17 + 0.2 * q) + r * 6.28)) * 0.22;
    float d = length(p - (id + 0.5 + way) * cell) / (size * (0.6 + 0.4 * q));
    float glow = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(time * (0.5 + r) + q * 40.0), 2.0);
    return step(fract(r * 5.3 + q), part) * glow * (smoothstep(1.0, 0.4, d) + 0.45 * exp(-d * 0.55) * smoothstep(cell * 0.28 / size, 0.0, d));
}
void main() {
    vec2 p = qt_TexCoord0 * res;
    vec3 s = seen();
    float part = amount * 0.8;
    float a = s.x * 0.7 * lights(p, 300.0, 7.0, 1.0, part) + s.y * 0.8 * lights(p + 90.0, 170.0, 4.6, 2.0, part) + s.z * 0.7 * lights(p + 30.0, 96.0, 2.8, 3.0, part);
    show(mix(tint.rgb, vec3(1.0), 0.3), a * (0.65 + 0.6 * level));
}
