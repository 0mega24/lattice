#version 440
#extension GL_GOOGLE_include_directive : enable
// A slice of the wallpaper picker's ribbon: straight sides, a top and a bottom that each have their own slant, round corners.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 full;      // the item: the slice and its slant
    vec2 body;      // the slice
    vec2 drawn;     // the picture as drawn
    vec2 centre;    // the point of the picture in the middle, 0 to 1
    float upper;    // how far the right end of the top edge is above its left end
    float lower;    // the same for the bottom edge
    float light;
    float colour;
    float radius;
};
layout(binding = 1) uniform sampler2D source;

#include "quad.glsl"

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * full;
    float d = quad(p, body, upper, lower, radius);
    float inside = clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0);
    vec3 c = texture(source, p / drawn + centre).rgb;
    c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, colour) * light;
    fragColor = vec4(c, 1.0) * inside * qt_Opacity;
}
