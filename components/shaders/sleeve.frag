#version 440
#extension GL_GOOGLE_include_directive : enable
// A picture in the shape of a piece, cut to fill it (components/CutPicture.qml).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 full;      // the item: the piece and its slant
    vec2 body;      // the piece
    float before;   // the slant of the left side, a tangent
    float after;    // the same for the right side
    float radius;   // the corners of the left side
    float radiusAfter;
    float aspect;   // of the picture
};
layout(binding = 1) uniform sampler2D source;
#include "quad.glsl"

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * full;
    float d = quad(p.yx, body.yx, before * body.y, after * body.y, p.x < 0.0 ? radius : radiusAfter);
    float wide = max(full.x, full.y * aspect);
    vec2 at = 0.5 + p / vec2(wide, wide / aspect);
    fragColor = texture(source, at) * clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0) * qt_Opacity;
}
