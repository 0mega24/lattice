#version 440
// Duotone: the brightness of `source` picks a colour between `low` and
// `high`, so a full-colour app icon keeps its detail in the theme's two tones.
// The texture is premultiplied: brightness is taken from the straight colour
// and the result is scaled by alpha again, so soft edges stay soft.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 low;   // colour of the darkest parts
    vec4 high;  // colour of the brightest parts
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 c = texture(source, qt_TexCoord0);
    float lum = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722)) / max(c.a, 1e-4);
    fragColor = vec4(mix(low.rgb, high.rgb, clamp(lum, 0.0, 1.0)), 1.0) * c.a * qt_Opacity;
}
