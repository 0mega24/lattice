#version 440
// Shards crossing: low-poly triangles turn over one by one, the ones nearest to the primary
// first. The mesh lies on the desktop, so it runs on from one screen to the next.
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
};
// The textures hold the whole image; sample the part the screen shows, at a desktop position.
#define FROM(p) texture(from, fromCrop.xy + clamp((p - rect.xy) / rect.zw, 0.0, 1.0) * fromCrop.zw).rgb
#define TO(p) texture(to, toCrop.xy + clamp((p - rect.xy) / rect.zw, 0.0, 1.0) * toCrop.zw).rgb
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;

const float PI = 3.14159265;
const float SIDE = 122.0;  // triangle size, in logical pixels

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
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
    // The triangle p is in, on a sheared grid, and its centre.
    vec2 g = p / SIDE;
    g.x += g.y * 0.5;
    vec2 cell = floor(g), f = fract(g);
    float upper = step(1.0, f.x + f.y);
    vec2 centre = cell + mix(vec2(0.33), vec2(0.67), upper);
    centre = vec2(centre.x - centre.y * 0.5, centre.y) * SIDE;

    float d = distance(centre, nearest(centre)) / reach;
    float when = clamp(d, 0.0, 1.0) * 0.62 + hash(cell + upper * 7.3) * 0.16;
    float k = clamp((progress - when) / 0.2, 0.0, 1.0);
    float face = abs(cos(PI * k));  // 0 while the triangle is edge-on
    float flat_ = smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.75, 1.0, k));
    vec3 c = k < 0.5 ? mix(a, FROM(centre), flat_) : mix(b, TO(centre), flat_);
    c = c * (0.45 + 0.55 * face) + accent.rgb * (1.0 - face) * 0.22;
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
