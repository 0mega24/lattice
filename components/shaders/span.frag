#version 440
// Drawn over the wallpaper when a picture spans the screens. On the primary, the picture
// covers the sides that touch another screen and fades out inwards; elsewhere the picture is
// the wallpaper itself, and only the grain is added.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float turn;      // 0 shows `first`, 1 shows `second`
    float feather;   // width of the fade in pixels, 0 for no picture
    float grain;     // strength, 0 to 1
    vec4 edges;      // left, top, right, bottom: 1 where another screen touches
    vec2 res;        // screen size in pixels
};
layout(binding = 1) uniform sampler2D first;
layout(binding = 2) uniform sampler2D second;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

void main() {
    vec2 uv = qt_TexCoord0;
    float cover = 1.0;
    vec3 col = vec3(0.0);
    float a = 0.0;
    if (feather > 0.0) {
        vec2 near = uv * res / feather;
        vec2 far = (1.0 - uv) * res / feather;
        vec4 inside = smoothstep(0.0, 1.0, vec4(near, far));
        vec4 keep = mix(vec4(1.0), inside, edges);
        a = 1.0 - keep.x * keep.y * keep.z * keep.w;
        cover = a;
        col = mix(texture(first, uv).rgb, texture(second, uv).rgb, turn) * a;
    }
    // Grain: a little white or black over the picture, never over the real wallpaper.
    float n = hash(floor(uv * res)) - 0.5;
    float ga = abs(n) * grain * cover;
    fragColor = vec4(col * (1.0 - ga) + step(0.0, n) * ga, a + ga - a * ga) * qt_Opacity;
}
