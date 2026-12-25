#version 440
// One step of components/Wake.qml: the picture before it drifts, swirls and fades, and the way that the pointer went is put in.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float by;    // seconds since the last step
    float time;
    vec2 res;    // the screen in units
    vec2 now;    // the pointer, and where it was
    vec2 was;
};
layout(binding = 1) uniform sampler2D last;

// A slow turning current: the slope of a sum of waves, turned by a quarter, so nothing piles up.
vec2 current(vec2 p) {
    float a = p.x / 61.0 + time * 0.31, b = p.y / 47.0 - time * 0.23, c = (p.x + p.y) / 97.0 + time * 0.17, d = (p.x - p.y) / 37.0 - time * 0.41;
    return vec2(cos(b) * 1.1 + cos(c) * 0.8 - cos(d) * 0.6, -cos(a) * 1.0 - cos(c) * 0.8 - cos(d) * 0.6);
}
void main() {
    vec2 p = qt_TexCoord0 * res;
    vec2 pushed = texture(last, qt_TexCoord0).xy;
    vec4 a = texture(last, (p - by * (pushed * 1.6 + current(p) * 15.0 + vec2(0.0, -20.0))) / res);
    a *= exp(-by * vec4(1.5, 1.5, 0.5, 0.5));
    vec2 way = now - was;
    float far = length(way);
    vec2 to = p - was - way * clamp(dot(p - was, way) / max(far * far, 1e-3), 0.0, 1.0);
    float d2 = dot(to, to), fast = min(1.0, far / 14.0);
    float wide = exp(-d2 / 9000.0), thin = exp(-d2 / 1700.0);
    a.xy += (way * 0.45 + to / sqrt(d2 + 200.0) * 11.0 * fast) * wide;
    a.xy *= min(1.0, 90.0 / max(length(a.xy), 1e-3));
    a.z = max(a.z, wide * fast);
    // Slowly, so its head is thin.
    a.w = min(0.8, a.w + thin * fast * by * 5.0);
    fragColor = a;
}
