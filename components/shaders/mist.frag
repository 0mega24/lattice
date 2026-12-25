#version 440
#extension GL_GOOGLE_include_directive : require
#include "effect.glsl"
// Mist: slow banks that lie between the layers of the picture, thicker towards the ground.
float bank(vec2 p, float size, float speed, float seed) {
    p = p / size * vec2(0.55, 1.6) + vec2(time * speed, seed * 9.0);
    float n = noise(p) * 0.55 + noise(p * 2.1 + vec2(time * speed * 0.6, 3.0)) * 0.3 + noise(p * 4.3) * 0.15;
    return smoothstep(0.28, 0.72, n);
}
void main() {
    vec2 p = qt_TexCoord0 * res;
    vec3 s = seen();
    float low = smoothstep(0.15, 1.0, qt_TexCoord0.y), k = amount * (0.7 + 0.3 * level);
    float a = s.x * 0.22 * low * low * 1.6 * bank(p, 620.0, 0.05, 1.0);
    a = 1.0 - (1.0 - a) * (1.0 - s.y * 0.75 * low * bank(p, 460.0, 0.032, 2.0));
    a = 1.0 - (1.0 - a) * (1.0 - s.z * 0.85 * mix(0.35, 1.0, low) * bank(p, 330.0, 0.018, 3.0));
    show(mix(vec3(0.9, 0.93, 0.97), tint.rgb, 0.18), a * k);
}
