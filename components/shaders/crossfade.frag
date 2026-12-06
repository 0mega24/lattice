#version 440
// Plain crossfade: `from` fades into `to`, eased, with no blur so text stays
// readable while it changes.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;  // 0 → 1
};
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;

void main() {
    vec2 uv = qt_TexCoord0;
    fragColor = mix(texture(from, uv), texture(to, uv), smoothstep(0.0, 1.0, progress)) * qt_Opacity;
}
