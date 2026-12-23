#version 440
// A slice of the wallpaper picker's ribbon: straight sides, slanted top and bottom, no corners.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 full;      // the item: the slice and its slant
    vec2 body;      // the slice
    vec2 drawn;     // the picture as drawn
    float slant;    // how far the right side is above the left
    float light;
    float colour;
    float ground;   // darkens the lower part, for the words on it
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * full;
    float y = p.y + slant * p.x / body.x;
    float px = max(fwidth(y), 0.0001);
    float inside = clamp((0.5 * body.y - abs(y)) / px + 0.5, 0.0, 1.0);
    vec3 c = texture(source, p / drawn + 0.5).rgb;
    c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, colour) * light;
    c *= 1.0 - ground * 0.88 * smoothstep(0.36, 0.8, y / body.y + 0.5);
    fragColor = vec4(c, 1.0) * inside * qt_Opacity;
}
