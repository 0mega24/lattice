#version 440
// Wave crossing: the front of the primary's own transition leaves the primary and carries on
// across the other screens at one speed in every direction. In `cells` it is the ragged 8 px
// front of colonies, else a soft line of light, `rough` as the primary's.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;  // 0 → 1, linear
    float seed;
    float cells;     // 1 = colonies' cells
    float rough;     // how far the soft front strays from a straight line
    vec4 accent;
    vec4 rect;       // this screen, in logical pixels of the desktop: xy = position, zw = size
    vec4 prim;       // the primary screen, the same way
    float reach;     // distance from the primary to the farthest corner of any screen
    vec4 fromCrop;   // xy = offset, zw = scale of the screen inside the texture
    vec4 toCrop;
};
// The textures hold the whole image; sample the part the screen shows, at a desktop position.
#define FROM(p) texture(from, fromCrop.xy + clamp((p - rect.xy) / rect.zw, 0.0, 1.0) * fromCrop.zw).rgb
#define TO(p) texture(to, toCrop.xy + clamp((p - rect.xy) / rect.zw, 0.0, 1.0) * toCrop.zw).rgb
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;

const float PI = 3.14159265;
const float CELL = 8.0;  // Theme.grid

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
    vec3 c;
    if (cells > 0.5) {
        vec2 cell = floor(p / CELL);
        vec2 centre = (cell + 0.5) * CELL;
        float ragged = 0.7 + 0.5 * noise(cell / 9.0) + 0.2 * hash(cell);
        float when = distance(centre, nearest(centre)) / reach * ragged * 0.8;
        float k = step(when, progress);
        float ember = k * (1.0 - smoothstep(0.0, 0.07, progress - when)) * (1.0 - smoothstep(0.93, 1.0, progress));
        c = mix(mix(a, b, k), mix(accent.rgb, vec3(1.0), 0.15), 0.75 * ember);
    } else {
        float n = fbm(p / 1440.0 * 2.2 + seed * 0.37 + vec2(progress * 0.4, 0.0)) - 0.5;
        float front = progress * 1.55 - 0.2;
        float when = distance(p, nearest(p)) / reach + n * rough;
        float k = smoothstep(front + 0.05, front - 0.05, when);
        float line = exp(-abs(when - front) / 0.035) * sin(PI * progress);
        // Both pictures bend a little where the front passes.
        vec2 bend = vec2(n * 0.05 * line) * prim.z;
        c = mix(FROM(p + bend), TO(p - bend), k) + accent.rgb * line * mix(0.3, 0.1, step(0.4, rough));
    }
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
