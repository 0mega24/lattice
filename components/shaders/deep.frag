#version 440
// The wallpaper in depth: four plates, each filled in behind what stands before it, that shift by the smooth depth inside each.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec4 crop;     // the screen inside the picture
    vec2 lean;     // how far what is nearest moves, as a part of the picture
    vec2 res;      // the screen in units of 1/1080 of its height
    vec2 lamp;     // the light, 0 to 1 on the screen
    float light;   // how bright it is
    float fog;     // how thick the fog is
    vec4 tint;
};
layout(binding = 1) uniform sampler2D p0;
layout(binding = 2) uniform sampler2D p1;
layout(binding = 3) uniform sampler2D p2;
layout(binding = 4) uniform sampler2D p3;
layout(binding = 5) uniform sampler2D d0;
layout(binding = 6) uniform sampler2D d1;

vec2 inside(vec2 u) {
    return 1.0 - abs(1.0 - abs(u));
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
float cloud(vec2 p) {
    float a = 0.0, w = 0.5;
    for (int i = 0; i < 4; i++) {
        a += w * noise(p);
        p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.0;
        w *= 0.5;
    }
    return a;
}
float deep(int k, vec2 u) {
    return k == 3 ? texture(d1, inside(u)).r : texture(d0, inside(u))[k];
}
// Where in plate k the point is that shows at `at`.
vec2 find(int k, vec2 at) {
    vec2 u = at;
    for (int i = 0; i < 4; i++)
        u = at - lean * deep(k, u);
    return u;
}
vec4 plate(int k, vec2 u) {
    u = inside(u);
    return k == 0 ? texture(p0, u) : k == 1 ? texture(p1, u) : k == 2 ? texture(p2, u) : texture(p3, u);
}
// How much of the lamp's light passes through the air before plate k on the way from the lamp to here.
float shafts(vec2 at, vec2 from, int k) {
    float sum = 0.0;
    vec2 by = (from - at) / 22.0, u = at + by * hash(gl_FragCoord.xy);
    for (int i = 0; i < 22; i++) {
        float a = plate(0, u).a;
        if (k > 1)
            a = max(a, plate(1, u).a);
        sum += 1.0 - a;
        u += by;
    }
    return sum / 22.0;
}
void main() {
    vec2 at = crop.xy + qt_TexCoord0 * crop.zw, p = qt_TexCoord0 * res, off = (qt_TexCoord0 - lamp) * res;
    vec2 from = crop.xy + lamp * crop.zw;
    vec3 warm = mix(vec3(1.0, 0.72, 0.42), tint.rgb, 0.25), color = vec3(0.0);
    // Fog has the color of the sky.
    vec3 mist = mix(textureLod(p3, vec2(0.5, 0.3), 0.0).rgb, vec3(0.9), 0.25);
    // From the ground to the front: the plate, what the lamp gives it, then the air before it.
    for (int k = 3; k >= 0; k--) {
        vec2 u = find(k, at);
        vec4 c = plate(k, u);
        float d = deep(k, u);
        if (light > 0.0 && k > 0) {
            // It hangs just behind the front plate, so that one stays dark before it.
            float dz = (0.42 - d) * 700.0, near = 1.0 / (1.0 + (dot(off, off) + dz * dz) / 32000.0);
            c.rgb += light * (c.rgb * 1.5 + 0.07 * c.a) * warm * near;
        }
        if (fog > 0.0) {
            // More of it the farther away, low over the ground, in drifts that move with their distance.
            float far = 1.0 - d, h = smoothstep(0.12, 0.75, qt_TexCoord0.y + 0.12 * far);
            float n = cloud(vec2(p.x / (420.0 - 230.0 * far) + time * (0.10 + 0.12 * d) + 11.0 * float(k), p.y / (150.0 - 70.0 * far) - time * 0.02));
            float a = fog * h * (0.04 + 0.96 * far * far) * smoothstep(0.22, 0.8, n);
            c.rgb = mix(c.rgb, mist * c.a, min(a, 0.92));
        }
        color = color * (1.0 - c.a) + c.rgb;
        if (light > 0.0 && k == 1) {
            float glow = 1.0 / (1.0 + dot(off, off) / 16000.0);
            color += light * warm * shafts(at, from, 1) * (0.42 * glow + 0.8 * exp(-dot(off, off) / 260.0));
        }
    }
    // Too bright: less of all, so its color stays.
    float most = max(color.r, max(color.g, color.b));
    color = mix(color / max(1.0, most), vec3(1.0), clamp((most - 1.0) * 0.35, 0.0, 0.8));
    color += (hash(gl_FragCoord.xy) - 0.5) / 255.0;
    fragColor = vec4(color, 1.0) * qt_Opacity;
}
