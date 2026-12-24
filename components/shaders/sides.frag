#version 440
#extension GL_GOOGLE_include_directive : enable
// A flat piece with a slanted left and right side and round corners (components/Piece.qml).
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
    vec4 fill;
    vec4 edge;      // a line of `thick` px inside the outline
    float thick;
};
#include "quad.glsl"

void main() {
    // The same shape as a picture of the ribbon, turned: its sides are the slanted ones.
    vec2 p = (qt_TexCoord0 - 0.5) * full;
    float d = quad(p.yx, body.yx, before * body.y, after * body.y, p.x < 0.0 ? radius : radiusAfter);
    float px = max(fwidth(d), 0.0001);
    vec4 c = mix(fill, edge + fill * (1.0 - edge.a), clamp(0.5 + (d + thick * px) / px, 0.0, 1.0));
    fragColor = c * clamp(0.5 - d / px, 0.0, 1.0) * qt_Opacity;
}
