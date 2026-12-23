#version 440
#extension GL_GOOGLE_include_directive : enable
// The open picture of the wallpaper picker while its frame is moved: from the part in the ribbon to the whole
// picture, which leans with its cuts so no corner is lost. What the screen does not show is dark.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 full;      // the item: the picture and its slant
    vec2 body;      // the picture
    vec2 drawn;     // the whole picture as drawn
    vec4 shows;     // what the screen shows: x, y, width, height, 0 to 1
    float upper;    // how far the right end of the two edges is above the left end
    float lower;
    float lean;     // the slant of the picture itself, a tangent
    float amount;   // how much of the frame is seen, 0 to 1
    float radius;
};
layout(binding = 1) uniform sampler2D source;

#include "quad.glsl"

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * full;
    float d = quad(p, body, upper, lower, radius);
    vec2 uv = vec2(p.x, p.y + lean * p.x) / drawn + 0.5;
    vec3 c = texture(source, uv).rgb;
    vec2 off = (abs(uv - shows.xy - shows.zw * 0.5) - shows.zw * 0.5) * drawn;
    float far = max(off.x, off.y);
    c *= 1.0 - 0.68 * amount * clamp(far + 0.5, 0.0, 1.0);
    c = mix(c, vec3(1.0), amount * clamp(far + 2.5, 0.0, 1.0) * clamp(0.5 - far, 0.0, 1.0));
    fragColor = vec4(c, 1.0) * clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0) * qt_Opacity;
}
