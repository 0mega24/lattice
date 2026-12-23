#version 440
// A picture of the desktop without its big clock: the lock brings that clock forward, and must not show it twice.
// Where a pixel is the wallpaper, darker (the clock's shadow), or on the way to the colour of a digit, the wallpaper
// takes its place; a window in front of the clock stays.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 place;     // the digits on the screen: xy = offset, zw = size, as parts of the screen
    vec4 ink;
    vec4 accent;
    vec2 texel;     // a few pixels of the digits' texture
    float gone;     // how much of the clock is taken away
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D wall;
layout(binding = 3) uniform sampler2D digits;

float digit(vec2 p) {
    float a = 0.0;
    for (int x = -1; x <= 1; x++)
        for (int y = -1; y <= 1; y++)
            a = max(a, texture(digits, p + vec2(x, y) * texel).a);
    return a;
}
// How far a colour is from the line between two others.
float off(vec3 c, vec3 a, vec3 b) {
    vec3 way = b - a;
    return distance(c, a + way * clamp(dot(c - a, way) / max(dot(way, way), 1e-4), 0.0, 1.0));
}

void main() {
    vec3 now = texture(source, qt_TexCoord0).rgb;
    vec3 bare = texture(wall, qt_TexCoord0).rgb;
    vec2 p = (qt_TexCoord0 - place.xy) / place.zw;
    float inside = step(0.0, p.x) * step(p.x, 1.0) * step(0.0, p.y) * step(p.y, 1.0);
    float far = off(now, bare, bare * 0.3);
    if (inside > 0.0 && digit(p) > 0.02)
        far = min(far, min(off(now, bare * 0.6, ink.rgb), off(now, bare * 0.6, accent.rgb)));
    fragColor = vec4(mix(now, bare, gone * inside * (1.0 - smoothstep(0.1, 0.18, far))), 1.0) * qt_Opacity;
}
