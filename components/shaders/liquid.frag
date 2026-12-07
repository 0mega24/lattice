#version 440
// Liquid transition: `to` flows in like water. A slowly drifting,
// domain-warped noise field sets where each pixel turns over, so the edge
// moves as soft rounded tendrils. Both images refract along the flow while
// the change runs, with a faint sheen on the waterline. It is clean at
// progress 0 and 1.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;  // 0 → 1
    float aspect;    // width / height
    float time;      // seconds, drives the drift
    float seed;      // new random value per transition
    vec2 dir;        // overall flow direction
    vec4 fromCrop;    // xy = offset, zw = scale of the screen inside the texture
    vec4 toCrop;
};
// The textures hold the whole image; sample the part the screen shows.
#define FROM(p) texture(from, fromCrop.xy + clamp(p, 0.0, 1.0) * fromCrop.zw)
#define TO(p) texture(to, toCrop.xy + clamp(p, 0.0, 1.0) * toCrop.zw)
layout(binding = 1) uniform sampler2D from;
layout(binding = 2) uniform sampler2D to;

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x),
               mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
    float v = 0.0, a = 0.5;
    mat2 r = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 4; i++) {
        v += a * noise(p);
        p = r * p * 2.02;
        a *= 0.5;
    }
    return v;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = (uv - 0.5) * vec2(aspect, 1.0) * 2.2 + seed * 0.37;
    float t = time * 0.35;

    // Domain warp: the field folds into itself and drifts, which reads as
    // currents rather than static clouds.
    vec2 q = vec2(fbm(p + vec2(0.0, t)), fbm(p + vec2(5.2, 1.3) - t));
    vec2 w = vec2(fbm(p + 3.0 * q + vec2(1.7, 9.2) + 0.6 * t),
                  fbm(p + 3.0 * q + vec2(8.3, 2.8) - 0.4 * t));
    float n = fbm(p + 3.0 * w);

    // A gentle tilt along `dir`, so the water comes in from one side
    // instead of appearing everywhere at once.
    float g = dot(uv - 0.5, dir) * 0.6;
    float field = clamp(n * 0.75 + g + 0.12, 0.0, 1.0);

    float soft = 0.08;
    float edge = mix(-soft, 1.0 + soft, progress);
    float m = smoothstep(edge - soft, edge + soft, field);  // 1 = still `from`

    // Refraction: offset along the warp, strongest mid-transition and on
    // the waterline.
    float k = sin(progress * 3.14159);
    float line = 1.0 - smoothstep(0.0, soft * 2.5, abs(field - edge));
    vec2 flow = (w - 0.5) * vec2(1.0, aspect) / aspect;
    vec2 off = flow * (0.025 * k + 0.035 * line * k);

    vec4 a = FROM(clamp(uv + off * (1.0 - m * 0.4), 0.0, 1.0));
    vec4 b = TO(clamp(uv - off * 0.7, 0.0, 1.0));
    vec4 c = mix(b, a, m);

    // Faint sheen where the water meets the old image.
    c.rgb += line * k * 0.06 * (0.6 + 0.4 * sin(n * 18.0 + t * 4.0));
    fragColor = c * qt_Opacity;
}
