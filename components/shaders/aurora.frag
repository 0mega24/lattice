#version 440
#extension GL_GOOGLE_include_directive : require
#include "effect.glsl"
// Aurora: curtains of light in the sky, behind all that is drawn. They rise with the level.
void main() {
    vec2 p = vec2(plane(2.0).x, qt_TexCoord0.y * res.y - wake().y * 0.4) / 1080.0;
    float sky = open > 0.5 ? seen().z : seen().x;
    float a = 0.0, mixed = 0.0;
    for (int i = 0; i < 3; i++) {
        float k = float(i), t = time * (0.035 + 0.012 * k);
        float x = p.x * (0.9 + 0.35 * k) + k * 3.7;
        float base = 0.36 + 0.09 * k + 0.13 * (noise(vec2(x * 1.3 + t, k * 5.0 + t)) - 0.5) + 0.05 * sin(x * 2.3 - t * 3.0);
        float up = base - p.y, tall = (0.26 + 0.12 * noise(vec2(x * 0.9 - t * 2.0, k))) * (0.75 + 0.6 * level);
        float bend = x + 0.12 * noise(vec2(x * 3.0, t * 2.0));
        float folds = 0.35 + 0.4 * noise(vec2(bend * 24.0, t * 4.0)) + 0.35 * noise(vec2(bend * 71.0, t * 7.0 + 4.0));
        float one = smoothstep(-0.025, 0.03, up) * exp(-max(up, 0.0) / tall * 1.7) * folds * (0.6 + 0.4 * noise(vec2(x * 0.8 - t, 9.0)));
        a += one * (0.55 - 0.1 * k);
        mixed += one * clamp(up / tall, 0.0, 1.0);
    }
    // As bright as light is, whatever the accent.
    vec3 one = tint.rgb / max(max(tint.r, tint.g), max(tint.b, 0.01)), other = mix(one.brg, vec3(1.0), 0.15);
    show(mix(mix(one, vec3(1.0), 0.2), other, clamp(mixed * 1.6, 0.0, 0.85)), min(a * 1.9 * amount, 0.8) * sky);
}
