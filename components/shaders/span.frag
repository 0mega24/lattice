#version 440
// Grain over the side screens' picture: a little white or black, never over the real wallpaper.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float grain;     // strength, 0 to 1
    vec2 res;        // screen size in pixels
};

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

void main() {
    float n = hash(floor(qt_TexCoord0 * res)) - 0.5;
    float a = abs(n) * grain;
    fragColor = vec4(vec3(step(0.0, n) * a), a) * qt_Opacity;
}
