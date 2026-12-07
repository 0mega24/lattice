#version 440
// Datamosh glitch transition: blocks jump sideways and swap from `from` to
// `to` at random, colour channels split, tear lines rip across and a few
// blocks invert. It settles cleanly at progress 0 and 1. With `reveal`, the
// target is transparent: a screenshot on an overlay glitches away to show the
// live screen beneath. Textures are
// premultiplied, so grain and inversion are scaled by alpha to leave
// transparent areas (outside shell panels) untouched.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;  // 0 → 1
    float aspect;    // width / height (unused, kept for a shared interface)
    float time;      // seconds, drives the flicker
    vec2 res;        // size in pixels
    float reveal;    // 1: `to` is transparent, so the glitch eats `from` away
    float seed;      // new random value per transition, so no two look alike
    vec4 fromCrop;    // xy = offset, zw = scale of the screen inside the texture
    vec4 toCrop;
};
// The textures hold the whole image; sample the part the screen shows.
#define FROM(p) texture(from, fromCrop.xy + clamp(p, 0.0, 1.0) * fromCrop.zw)
#define TO(p) texture(to, toCrop.xy + clamp(p, 0.0, 1.0) * toCrop.zw)
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

void main() {
    vec2 uv = qt_TexCoord0;
    float k = sin(progress * 3.14159);
    float tt = floor(time * 20.0) + seed;
    vec2 bid = floor(uv * vec2(12.0, 36.0));
    float r = hash(bid + tt), r2 = hash(bid.yy * 1.7 + tt);
    vec2 off = vec2((r - 0.5) * 0.25 * k * step(0.6, r2), 0.0);
    float row = floor(uv.y * 90.0);
    off.x += step(0.97, hash(vec2(row, tt))) * (hash(vec2(tt, row)) - 0.5) * 0.4 * k;  // tear lines
    vec2 u = fract(uv + off);
    float sel = step(hash(bid * 0.37 + floor(time * 8.0) + seed), progress);
    sel = mix(step(0.5, progress), sel, k);
    float s = 0.012 * k;  // channel split
    vec4 fa = FROM(u);
    vec4 tb = reveal > 0.5 ? vec4(0.0) : TO(u);
    fa.r = FROM(u + vec2(s, 0.0)).r;
    fa.b = FROM(u - vec2(s, 0.0)).b;
    if (reveal < 0.5) {
        tb.r = TO(u + vec2(s, 0.0)).r;
        tb.b = TO(u - vec2(s, 0.0)).b;
    }
    vec4 c = mix(fa, tb, sel);
    c.rgb = min(c.rgb, vec3(c.a));
    c.rgb *= 1.0 - 0.18 * k * step(0.5, fract(uv.y * res.y * 0.5));  // scanlines
    c.rgb += (hash(uv * res + tt) - 0.5) * 0.15 * k * c.a;            // grain
    c.rgb = mix(c.rgb, vec3(c.a) - c.rgb, step(0.985, r) * k);        // inverted blocks
    fragColor = clamp(c, 0.0, 1.0) * qt_Opacity;
}
