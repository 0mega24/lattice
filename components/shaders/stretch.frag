#version 440
// Stretch crossing, for a screen beside the primary: the edge of the primary's new wallpaper is
// pulled outwards like light, then settles into this screen's own picture. The front starts at
// the primary's edge and keeps one speed in every direction, on every screen.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;  // 0 → 1, linear
    float seed;
    vec4 accent;
    vec4 rect;       // this screen, in logical pixels of the desktop: xy = position, zw = size
    vec4 prim;       // the primary screen, the same way
    float reach;     // distance from the primary to the farthest corner of any screen
    vec4 fromCrop;   // xy = offset, zw = scale of the screen inside the texture
    vec4 toCrop;
    vec4 edgeCrop;   // the part of `edge` the primary shows
};
// The textures hold the whole image; sample the part the screen shows, at a desktop position.
#define FROM(p) texture(from, fromCrop.xy + clamp((p - rect.xy) / rect.zw, 0.0, 1.0) * fromCrop.zw).rgb
#define TO(p) texture(to, toCrop.xy + clamp((p - rect.xy) / rect.zw, 0.0, 1.0) * toCrop.zw).rgb
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;
layout(binding = 3) uniform sampler2D edge;  // the primary's new wallpaper, small
#define EDGE(p) texture(edge, edgeCrop.xy + clamp((p - prim.xy) / prim.zw, 0.0, 1.0) * edgeCrop.zw).rgb

const float PI = 3.14159265;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    mat2 r = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p = r * p * 2.02;
        a *= 0.5;
    }
    return v;
}

float ease(float x) {
    x = clamp(x, 0.0, 1.0);
    return x * x * (3.0 - 2.0 * x);
}

// The nearest point of the primary.
vec2 nearest(vec2 p) {
    return clamp(p, prim.xy, prim.xy + prim.zw);
}

void main() {
    vec2 p = rect.xy + qt_TexCoord0 * rect.zw;
    vec3 a = FROM(p), b = TO(p);
    if (progress <= 0.0 || progress >= 1.0) {
        fragColor = vec4(progress <= 0.0 ? a : b, 1.0) * qt_Opacity;
        return;
    }
    vec2 e = nearest(p);
    float d = distance(p, e) / reach;
    vec2 n = (p - e) / max(1.0, distance(p, e));
    float along = abs(n.x) > abs(n.y) ? p.y : p.x;

    float front = ease(progress / 0.72) * 1.12;
    float when = d + fbm(vec2(along / 160.0, seed)) * 0.1;
    // Each streak is one point just inside the edge, a little deeper the farther out it is.
    vec3 streak = EDGE(e - n * (3.0 + min(distance(p, e) * 0.1, prim.z * 0.1)));
    streak *= 1.0 + 0.35 * exp(-(front - when) * (front - when) / 0.02) * (1.0 - progress);

    float k = smoothstep(front, front - 0.05, when);
    float settled = ease((progress * 1.25 - 0.28 - d * 0.3) / 0.5);
    vec3 old = a * (1.0 - 0.25 * sin(PI * progress) * (1.0 - k));
    fragColor = vec4(mix(old, mix(streak, b, settled), k), 1.0) * qt_Opacity;
}
