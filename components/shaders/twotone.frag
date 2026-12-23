#version 440
// Two tones: the brightness of `source` picks a colour between `low` and
// `high`, so a full-colour app icon keeps its detail in the theme's tones. `keep`
// leaves that much of its own colour, so its parts and other icons stay apart.
// The texture is premultiplied: brightness is taken from the straight colour
// and the result is scaled by alpha again, so soft edges stay soft.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 low;   // colour of the darkest parts
    vec4 high;  // colour of the brightest parts
    float keep; // 0: only the two tones, 1: the icon as it is
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 c = texture(source, qt_TexCoord0);
    vec3 own = c.rgb / max(c.a, 1e-4);
    float lum = clamp(dot(own, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0);
    fragColor = vec4(mix(mix(low.rgb, high.rgb, lum), own, keep), 1.0) * c.a * qt_Opacity;
}
