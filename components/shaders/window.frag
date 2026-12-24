#version 440
// A window in the picture of its workspace (surfaces/SpacePicture.qml): its own picture with round corners. That has no alpha, a
// see-through window comes dark: where it is dark the soft wallpaper behind it comes through.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 body;
    vec4 part;      // of the wallpaper: corner and size, in texture coordinates
    vec4 fill;      // before there is a picture
    float there;    // 1 with a picture
    float radius;
    float through;  // how much of the wallpaper
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D soft;

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * body;
    vec2 q = abs(p) - 0.5 * body + radius;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
    vec3 back = texture(soft, part.xy + qt_TexCoord0 * part.zw).rgb;
    vec3 own = texture(source, qt_TexCoord0).rgb;
    float dark = 1.0 - max(own.r, max(own.g, own.b));
    vec3 c = mix(mix(back, fill.rgb, 0.62), own + back * through * dark * dark, there);
    fragColor = vec4(c, 1.0) * clamp(0.5 - d / max(fwidth(d), 0.0001), 0.0, 1.0) * qt_Opacity;
}
