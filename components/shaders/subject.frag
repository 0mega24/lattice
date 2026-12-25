#version 440
// Something on the wallpaper that goes behind its subject: `source`, less what the subject covers. scripts/wallmap makes both pictures:
// `cut` is how much of each point the subject covers, with the soft edges of hair and leaves (r), what is drawn of it (g), and
// whether it is line art (b); `map` holds the distance to its outline, which moves the outline out or in and makes it soft.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 place;     // the item on the screen: xy = offset, zw = size, as parts of the screen
    vec4 crop;      // the screen inside the map
    float scale;    // screen pixels per map pixel
    float grow;     // how far the outline moves out, screen pixels
    float feather;  // how far from its outline inwards the subject fades in, screen pixels
    vec2 lean;      // how far what is nearest moves, as a part of the map, and in which channel of `inside` its depth is
    vec3 which;
    float lines;    // 1: only the lines of line art cover, and its body is clear
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D map;
layout(binding = 3) uniform sampler2D cut;
layout(binding = 4) uniform sampler2D inside;

const float SD_RANGE = 16.0;  // must match scripts/wallmap

void main() {
    vec2 at = crop.xy + (place.xy + qt_TexCoord0 * place.zw) * crop.zw;
    vec2 here = at;
    for (int i = 0; i < 4 && lean != vec2(0.0); i++)
        at = here - lean * dot(texture(inside, at).rgb, which);
    vec3 part = texture(cut, at).rgb;
    float covered = part.r;
    float d = (texture(map, at).b * 2.0 - 1.0) * SD_RANGE * scale;
    float soft = 1.0 + 0.35 * abs(grow);
    float moved = 1.0 - smoothstep(grow - soft, grow + soft, d);
    covered = grow > 0.0 ? max(covered, moved) : grow < 0.0 ? min(covered, moved) : covered;
    if (feather > 0.0)
        covered *= smoothstep(0.0, feather, grow - d);
    // The lines are the picture's own edge: always sharp.
    covered = mix(covered, max(covered * (1.0 - lines), part.g), part.b);
    fragColor = texture(source, qt_TexCoord0) * (1.0 - covered) * qt_Opacity;
}
