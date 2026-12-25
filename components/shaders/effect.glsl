// What the effects over the wallpaper share (components/WallpaperEffect.qml). An effect has three planes in depth: 0 in front of
// the picture, 1 behind what is near in it, 2 behind all but its ground. `seen` is how much of a plane a point of the screen shows.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;     // seconds, only while it moves
    float amount;   // 0 to 1: how much of it
    float level;    // 0 to 1: the music or the load
    float open;     // 1: plane 0 is in front of everything
    float covers;   // 1: the pictures below are there
    vec2 res;       // the screen in units of 1/1080 of its height
    vec4 tint;      // the accent
    vec4 crop;      // the screen inside the cuts
    vec2 from;      // where the screen is on the desktop, in the same units
    vec2 lean;      // how far what is nearest leans away from the pointer
    float stirs;    // 1: the picture `trail` is there
};
layout(binding = 1) uniform sampler2D nearCut;
layout(binding = 2) uniform sampler2D farCut;
layout(binding = 3) uniform sampler2D trail;

// What the pointer left there (components/Wake.qml): how far it pushes, how much mist it cleared, how much smoke.
vec4 wake() {
    return stirs * texture(trail, qt_TexCoord0);
}
// The place of this point in plane 0, 1 or 2, on the whole desktop: what is far leans less and is pushed less.
vec2 plane(float n) {
    return from + qt_TexCoord0 * res - lean * (1.4 - 0.55 * n) - wake().xy * (1.0 - 0.3 * n);
}

vec3 seen() {
    vec2 at = crop.xy + qt_TexCoord0 * crop.zw;
    float near = 1.0 - covers * texture(nearCut, at).r, far = 1.0 - covers * texture(farCut, at).r;
    return vec3(mix(near, 1.0, open), near, min(near, far));
}
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// Light over the picture. A little noise keeps slow gradients free of bands.
void show(vec3 color, float alpha) {
    float a = clamp(alpha + (hash(gl_FragCoord.xy) - 0.5) / 255.0 * step(0.002, alpha), 0.0, 1.0);
    fragColor = vec4(color * a, a) * qt_Opacity;
}
