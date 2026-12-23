#version 440
// A slat of the wallpaper picker: a window with round corners and slanted top and bottom on an upright
// picture. Drawn here and not with clips, so the slanted edges are smooth and nothing is copied
// to a layer. The picture keeps one scale, so a slat that grows opens the window taller.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 full;      // the item: the slat, its slant and the margin for the shadow
    vec2 body;      // the slat
    vec2 drawn;     // the picture as drawn
    float margin;
    float slant;    // how far the right side is above the left
    float corner;
    float lift;     // 1 for the selected slat: a ring, a shadow and full colour
    float hover;
    float place;    // the item's place in the strip, which fades out at both ends
    float span;
};
layout(binding = 1) uniform sampler2D source;

// Distance to the edge of the slat from its middle: negative inside.
float slat(vec2 p) {
    vec2 q = abs(vec2(p.x, p.y + slant * p.x / body.x)) - 0.5 * body + corner;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
}

void main() {
    vec2 at = qt_TexCoord0 * full;
    vec2 p = at - 0.5 * full;
    float d = slat(p);
    float inside = clamp(0.5 - d, 0.0, 1.0);

    vec3 c = texture(source, p / drawn + 0.5).rgb;
    float shade = mix(mix(0.6, 0.9, hover), 1.0, lift);
    c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, mix(0.85, 1.0, lift)) * shade;
    float ring = lift * 0.5 * clamp(2.0 + d, 0.0, 1.0);
    c = mix(c, vec3(1.0), ring);

    float fall = clamp(1.0 - slat(p - vec2(0.0, margin * 0.3)) / (margin * 0.7), 0.0, 1.0);
    float shadow = lift * 0.35 * fall * fall * fall;

    float y = (place + at.y) / span;
    float edge = clamp(min(y, 1.0 - y) / 0.14, 0.0, 1.0);
    fragColor = vec4(c * inside, mix(shadow, 1.0, inside)) * edge * qt_Opacity;
}
