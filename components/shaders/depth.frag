#version 440
// Something on the wallpaper that goes behind its subject: `source`, cut where the map of
// scripts/wallmap says the subject is. The map holds the distance to the subject's edge, so the cut
// is sharp at any screen size.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 place;     // the item on the screen: xy = offset, zw = size, as parts of the screen
    vec4 crop;      // the screen inside the map
    float scale;    // screen pixels per map pixel
    float soft;     // half the width of the edge, screen pixels
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D map;

const float SD_RANGE = 16.0;  // must match scripts/wallmap

void main() {
    vec2 screen = place.xy + qt_TexCoord0 * place.zw;
    float d = (texture(map, crop.xy + screen * crop.zw).b * 2.0 - 1.0) * SD_RANGE * scale;
    fragColor = texture(source, qt_TexCoord0) * smoothstep(-soft, soft, d) * qt_Opacity;
}
