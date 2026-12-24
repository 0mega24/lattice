#version 440
#extension GL_GOOGLE_include_directive : enable
// The part of a drawn picture that a piece with slanted sides shows (surfaces/SpacePiece.qml).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 full;      // the item: the piece and its slant
    vec2 body;      // the piece
    vec2 at;        // the corner of the picture, from that of the piece
    vec2 size;      // of the picture
    float before;   // the slant of the left side, a tangent
    float after;    // the same for the right side
    float radius;
};
layout(binding = 1) uniform sampler2D source;
#include "quad.glsl"

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * full;
    float d = quad(p.yx, body.yx, before * body.y, after * body.y, radius);
    fragColor = texture(source, (p + 0.5 * body - at) / size) * clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0) * qt_Opacity;
}
