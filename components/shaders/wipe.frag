#version 440
// Directional wipe: a soft edge travels along `dir`, uncovering `to` behind
// it. With `push`, `from` slides out ahead of the edge and `to` slides in
// after it, so the change reads as motion in that direction.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;  // 0 → 1
    float aspect;    // width / height
    vec2 dir;        // unit direction of travel, in screen space (y down)
    float softness;  // edge width, as a fraction of the sweep
    float push;      // how far the images slide, in texture coordinates
    vec4 fromCrop;    // xy = offset, zw = scale of the screen inside the texture
    vec4 toCrop;
};
// The textures hold the whole image; sample the part the screen shows.
#define FROM(p) texture(from, fromCrop.xy + clamp(p, 0.0, 1.0) * fromCrop.zw)
#define TO(p) texture(to, toCrop.xy + clamp(p, 0.0, 1.0) * toCrop.zw)
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;

void main() {
    vec2 uv = qt_TexCoord0;
    // Position along `dir` in aspect-corrected space, so diagonal edges keep
    // their angle on wide screens: 0 where the wipe starts, 1 where it ends.
    vec2 q = (uv - 0.5) * vec2(aspect, 1.0);
    float range = 0.5 * (aspect * abs(dir.x) + abs(dir.y));
    float t = dot(q, dir) / max(range, 1e-4) * 0.5 + 0.5;
    float soft = max(softness, 1e-4);
    float front = progress * (1.0 + soft);
    float m = 1.0 - smoothstep(front - soft, front, t);
    vec2 slide = dir / vec2(aspect, 1.0) * push;
    vec4 a = FROM(uv - slide * progress);
    vec4 b = TO(uv + slide * (1.0 - progress));
    fragColor = mix(a, b, m) * qt_Opacity;
}
