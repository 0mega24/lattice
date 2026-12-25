#version 440
#extension GL_GOOGLE_include_directive : require
#include "effect.glsl"
// Smoke from the pointer, behind what is near. `trail` is how thick it is (components/Smoke.qml); light comes from above through it.
float thick(vec2 at) {
    return texture(trail, at).r;
}
void main() {
    float a = stirs * thick(qt_TexCoord0);
    if (a < 0.002) {
        fragColor = vec4(0.0);
        return;
    }
    float over = 0.0;
    vec2 up = vec2(-3.0, -7.0) / res;
    for (int i = 1; i <= 6; i++)
        over += thick(qt_TexCoord0 + up * (float(i) - 0.5 * hash(gl_FragCoord.xy)));
    float lit = exp(-0.55 * over);
    vec3 color = mix(vec3(0.34, 0.35, 0.40), vec3(0.97, 0.97, 1.0), lit);
    color = mix(color, tint.rgb, 0.16);
    show(color, (1.0 - exp(-2.6 * a * (0.5 + amount))) * 0.92 * seen().y);
}
