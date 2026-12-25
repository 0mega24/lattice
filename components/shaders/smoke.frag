#version 440
#extension GL_GOOGLE_include_directive : require
#include "effect.glsl"
// Smoke: only where the pointer went, a thread that curls up and thins out, most of it behind what is near.
float billow(vec2 p, float size, float seed) {
    p = p / size + vec2(seed * 7.0, time * 0.2);
    vec2 bend = vec2(noise(p * 1.3 + time * 0.13), noise(p * 1.3 + 9.0 - time * 0.11)) - 0.5;
    p += 2.2 * bend;
    // Ridges, not blobs: smoke is sheets that one sees from the side.
    float a = 1.0 - abs(2.0 * noise(p * vec2(1.0, 0.7)) - 1.0), b = 1.0 - abs(2.0 * noise(p * 2.3 + bend * 3.0) - 1.0);
    return a * a * 0.65 + b * b * 0.35;
}
// How much of a plane shows: thick where the pointer just was, only the ridges where it has thinned out.
float sheet(float thick, float n) {
    return smoothstep(1.0 - 1.05 * sqrt(thick), 1.45 - 0.9 * sqrt(thick), n + 0.12) * smoothstep(0.0, 0.25, thick);
}
void main() {
    vec3 s = seen();
    float thick = wake().w;
    if (thick < 0.006) {
        fragColor = vec4(0.0);
        return;
    }
    float a = 1.0 - s.x * 0.1 * sheet(thick, billow(plane(0.0), 150.0, 1.0));
    a *= 1.0 - s.y * 0.42 * sheet(thick, billow(plane(1.0), 105.0, 2.0));
    a *= 1.0 - s.z * 0.42 * sheet(thick, billow(plane(2.0), 70.0, 3.0));
    show(mix(vec3(0.9, 0.92, 0.95), tint.rgb, 0.25), (1.0 - a) * min(1.4 * amount * (1.0 + 0.6 * level), 1.0));
}
