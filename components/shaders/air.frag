#version 440
// One step of the air that carries the smoke (components/Smoke.qml). Red is how fast it spins, green the stream function: the air
// moves along its lines, so it only ever turns and never piles up. Each step relaxes it once at a few sizes, from where it was.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float by;     // seconds since the last step
    float time;
    vec2 res;     // the screen in units of 1/1080 of its height
    vec2 now;     // the pointer, and where it was
    vec2 was;
    vec2 cell;    // one point of this picture in units
};
layout(binding = 1) uniform sampler2D last;
layout(binding = 2) uniform sampler2D ink;

float smoke(vec2 p) {
    return min(texture(ink, p / res).r, 1.5);
}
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
vec2 flow(vec2 p) {
    vec2 e = cell;
    return 100.0 * vec2(texture(last, (p + vec2(0, e.y)) / res).g - texture(last, (p - vec2(0, e.y)) / res).g,
                       -texture(last, (p + vec2(e.x, 0)) / res).g + texture(last, (p - vec2(e.x, 0)) / res).g) / (2.0 * e.yx);
}
void main() {
    vec2 p = qt_TexCoord0 * res;
    vec2 from = p - by * flow(p - 0.5 * by * flow(p));
    float spin = texture(last, from / res).r * exp(-0.55 * by);
    // Warm smoke rises, so its sides turn; and it is never quite even.
    float side = (smoke(p + vec2(7, 0)) - smoke(p - vec2(7, 0))) / 14.0;
    spin -= by * 330.0 * side;
    float here = smoke(p);
    spin += by * 26.0 * min(here, 0.6) * (noise(p / 23.0 + vec2(time * 0.7, time * 1.1)) - 0.5);
    // The pointer drags the air along.
    vec2 way = now - was, v = way / max(by, 0.008);
    float far = length(way), fast = length(v);
    v *= min(1.0, 700.0 / max(fast, 1.0));
    vec2 to = p - was - way * clamp(dot(p - was, way) / max(far * far, 1e-3), 0.0, 1.0);
    float g = exp(-dot(to, to) / 1100.0);
    spin += 7.0 * by * g * (v.y * -to.x + v.x * to.y) / 550.0;
    spin = clamp(spin, -40.0, 40.0);
    float sum = 0.0, all = 0.0;
    for (int i = 0; i < 4; i++) {
        float n = i == 0 ? 1.0 : i == 1 ? 2.0 : i == 2 ? 5.0 : 11.0, w = i == 0 ? 1.0 : 0.6;
        vec2 e = cell * n, a = vec2(e.x, 0), b = vec2(0, e.y);
        vec2 q1 = texture(last, (p + a) / res).rg, q2 = texture(last, (p - a) / res).rg, q3 = texture(last, (p + b) / res).rg, q4 = texture(last, (p - b) / res).rg;
        sum += w * ((q1.g + q2.g + q3.g + q4.g) / 4.0 + e.x * e.y * mix(spin, (q1.r + q2.r + q3.r + q4.r) / 4.0, i == 0 ? 0.0 : 0.7) / 400.0);
        all += w;
    }
    vec2 edge = smoothstep(vec2(0.0), vec2(0.03), qt_TexCoord0) * smoothstep(vec2(0.0), vec2(0.03), 1.0 - qt_TexCoord0);
    fragColor = vec4(spin, clamp(sum / all, -600.0, 600.0) * edge.x * edge.y, 0.0, 1.0);
}
