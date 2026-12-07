#version 440
// Colonies transition: a few colonies of the new wallpaper land at random
// places and moments and eat through the old one in crisp 8 px cells (the
// shell's grid). Each cell flashes in the accent for a moment as it turns.
// Cells no colony reaches in time arrive on their own near the end, so the
// image is whole at progress 1. Everything comes from `seed`: no map.
// Run it with linear progress.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;  // 0 → 1, linear
    vec2 res;        // screen size in pixels
    float seed;
    vec4 accent;
    vec4 fromCrop;    // xy = offset, zw = scale of the screen inside the texture
    vec4 toCrop;
};
// The textures hold the whole image; sample the part the screen shows.
#define FROM(p) texture(from, fromCrop.xy + clamp(p, 0.0, 1.0) * fromCrop.zw)
#define TO(p) texture(to, toCrop.xy + clamp(p, 0.0, 1.0) * toCrop.zw)
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;

const float CELL = 8.0;     // Theme.grid
const int COLONIES = 9;
const float SPEED = 0.75;   // progress per screen height of growth
const float EMBER = 0.05;   // how long a turning cell glows, in progress

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void main() {
    vec2 uv = qt_TexCoord0;
    // Every pixel of a cell takes the cell's time, so the edges stay crisp.
    vec2 cell = floor(uv * res / CELL);
    vec2 centre = (cell + 0.5) * CELL / res;
    float aspect = res.x / max(res.y, 1.0);
    vec2 p = vec2(centre.x * aspect, centre.y);

    // Ragged fronts: growth distance stretched by noise at two scales.
    float rough = 0.75 + 0.5 * noise(cell / 9.0) + 0.15 * hash(cell);
    // Stragglers, done by 0.92 so their glow ends before progress 1.
    float when = 0.78 + 0.14 * hash(cell + 3.7);
    for (int i = 0; i < COLONIES; i++) {
        float fi = float(i);
        vec2 c = vec2(hash(vec2(fi, 1.3)) * aspect, hash(vec2(fi, 7.9)));
        // The first colony lands at once, so the change starts on the key press.
        float start = i == 0 ? 0.0 : 0.35 * hash(vec2(fi, 4.1));
        when = min(when, start + distance(p, c) * rough * SPEED);
    }

    float t = progress;
    float k = step(when, t);
    float ember = k * (1.0 - smoothstep(0.0, EMBER, t - when)) * (1.0 - smoothstep(0.95, 1.0, t));
    vec3 c = mix(FROM(uv).rgb, TO(uv).rgb, k);
    c = mix(c, mix(accent.rgb, vec3(1.0), 0.15), 0.75 * ember);
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
