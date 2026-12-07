#version 440
// Plain crossfade: `from` fades into `to`, eased, with no blur so text stays
// readable while it changes.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;  // 0 → 1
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
    fragColor = mix(FROM(uv), TO(uv), smoothstep(0.0, 1.0, progress)) * qt_Opacity;
}
