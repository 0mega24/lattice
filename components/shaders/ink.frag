#version 440
// One step of the smoke itself: it goes with the air (air.frag), thins out, and comes from where the pointer moves. Red is how thick it is.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float by;
    float time;
    vec2 res;
    vec2 now;
    vec2 was;
    vec2 cell;    // one point of the picture of the air in units
    vec2 dot1;    // one point of this picture in units
};
layout(binding = 1) uniform sampler2D last;
layout(binding = 2) uniform sampler2D air;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float curl(vec2 p) {
    return noise(p / 34.0 + vec2(0.0, time * 0.5)) * 34.0 + noise(p / 15.0 - vec2(time * 0.6, 0.0)) * 13.0;
}
vec2 flow(vec2 p) {
    vec2 e = cell;
    vec2 v = 100.0 * vec2(texture(air, (p + vec2(0, e.y)) / res).g - texture(air, (p - vec2(0, e.y)) / res).g,
                         -texture(air, (p + vec2(e.x, 0)) / res).g + texture(air, (p - vec2(e.x, 0)) / res).g) / (2.0 * e.yx);
    // What is too small for the picture of the air: it draws the smoke out into threads.
    float c = curl(p);
    return v + 13.0 * vec2(curl(p + vec2(0, 1)) - c, c - curl(p + vec2(1, 0))) + vec2(0.0, -16.0);
}
// Sharper than the plain mean of four points, or the threads are gone after a second.
float sharp(vec2 p) {
    vec2 at = p / dot1 - 0.5, i = floor(at), f = at - i;
    vec2 a = f * (-0.5 + f * (1.0 - 0.5 * f)), b = 1.0 + f * f * (-2.5 + 1.5 * f), c = f * (0.5 + f * (2.0 - 1.5 * f)), d = f * f * (-0.5 + 0.5 * f);
    vec2 m = b + c, k = dot1 / res, u0 = (i - 0.5) * k, u1 = (i + 0.5 + c / m) * k, u2 = (i + 2.5) * k;
    float s = texture(last, vec2(u1.x, u0.y)).r * m.x * a.y + texture(last, vec2(u0.x, u1.y)).r * a.x * m.y + texture(last, u1).r * m.x * m.y
        + texture(last, vec2(u2.x, u1.y)).r * d.x * m.y + texture(last, vec2(u1.x, u2.y)).r * m.x * d.y;
    return s / (m.x * a.y + a.x * m.y + m.x * m.y + d.x * m.y + m.x * d.y);
}
void main() {
    vec2 p = qt_TexCoord0 * res, from = p - by * flow(p - 0.5 * by * flow(p));
    float a = max(0.0, sharp(from));
    a = max(0.0, a * exp(-0.3 * by) - 0.012 * by);
    vec2 way = now - was;
    float far = length(way), t = clamp(dot(p - was, way) / max(far * far, 1e-3), 0.0, 1.0);
    vec2 to = p - was - way * t;
    float puff = noise(p / 11.0 + time * 3.0);
    // As much for each part of the way, however fast it went.
    a += 0.75 * min(1.0, far / 14.0) * (exp(-dot(to, to) / 170.0) * (0.45 + 1.0 * puff * puff) + 0.12 * exp(-dot(to, to) / 900.0));
    fragColor = vec4(min(a, 2.0), 0.0, 0.0, 1.0);
}
