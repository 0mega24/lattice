#version 440
// Outline transition: a line traces the new wallpaper's subject, the subject
// fills in from its outline, then the rest of the new image spreads outwards
// from it. `map` comes from scripts/wallmap: R = position along the outline,
// G = flip order (0 on the outline), B = signed distance to the subject
// (positive outside). It is clean at progress 0 and 1. Run it with linear
// progress: the phases have their own easing.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;   // 0 → 1, linear
    vec4 mapCrop;     // xy = offset, zw = scale of the screen inside the map
    float mapScale;   // screen pixels per map pixel
    vec4 accent;
    vec4 fromCrop;    // xy = offset, zw = scale of the screen inside the texture
    vec4 toCrop;
};
// The textures hold the whole image; sample the part the screen shows.
#define FROM(p) texture(from, fromCrop.xy + clamp(p, 0.0, 1.0) * fromCrop.zw)
#define TO(p) texture(to, toCrop.xy + clamp(p, 0.0, 1.0) * toCrop.zw)
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;
layout(binding = 3) uniform sampler2D map;

const float PI = 3.14159265;
const float SD_RANGE = 16.0;  // must match scripts/wallmap
const float LINE_W = 1.4;     // half width of the line, screen pixels
const float FEATHER = 0.015;  // softness of the flip front, in order units

float ease(float x) {
    x = clamp(x, 0.0, 1.0);
    return x * x * (3.0 - 2.0 * x);
}

// 1 in the part of the phase that has already flipped, with a soft front.
float flipped(float order, float front) {
    return smoothstep(front, front - FEATHER, order);
}

float glowAt(float order, float front) {
    return exp(-abs(order - front) / 0.012) * sin(PI * clamp(front, 0.0, 1.0));
}

void main() {
    vec2 uv = qt_TexCoord0;
    float t = progress;
    vec3 m = texture(map, mapCrop.xy + uv * mapCrop.zw).rgb;
    float sd = (m.b * 2.0 - 1.0) * SD_RANGE * mapScale;
    float inside = clamp(0.5 - sd / max(fwidth(sd), 1.0), 0.0, 1.0);

    // Phase fronts. Each overshoots both ends so nothing shows at 0 or 1.
    float drawP = ease((t - 0.02) / 0.36) * 1.02 - 0.01;
    float fIn = ease((t - 0.28) / 0.34) * 1.04 - 0.02;
    float fOut = ease((t - 0.50) / 0.50) * 1.04 - 0.02;

    vec3 a = FROM(uv).rgb;
    vec3 b = TO(uv).rgb;
    // The old wallpaper steps back a little while the line is drawn.
    float back = sin(PI * clamp(t / 0.9, 0.0, 1.0));
    a = mix(a, vec3(dot(a, vec3(0.2126, 0.7152, 0.0722))), 0.25 * back) * (1.0 - 0.18 * back);

    float k = mix(flipped(m.g, fOut), flipped(m.g, fIn), inside);
    vec3 c = mix(a, b, k);
    float glow = mix(glowAt(m.g, fOut) * (1.0 - k), glowAt(m.g, fIn), inside);
    c += accent.rgb * 0.35 * glow;

    // The line: only near the edge, drawn along R up to drawP, then fades.
    float near = 1.0 - smoothstep(LINE_W - 0.75, LINE_W + 0.75, abs(sd));
    float drawn = smoothstep(drawP + 0.004, drawP - 0.004, m.r);
    float tip = exp(-abs(m.r - drawP) / 0.01);
    float fade = 1.0 - ease((t - 0.55) / 0.25);
    vec3 ink = mix(accent.rgb, vec3(1.0), 0.55);
    c = mix(c, ink + accent.rgb * tip, near * drawn * fade * 0.9);

    fragColor = vec4(c, 1.0) * qt_Opacity;
}
