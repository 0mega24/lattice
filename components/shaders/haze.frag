#version 440
// The blurred session under its shade, with grain finer than one step of colour: a wide blur in dark colours has
// steps that the eye sees as edges, like a poster.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 shade;
    float dim;
    float grain;    // in steps of 1/255
};
layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

void main() {
    vec3 c = mix(texture(source, qt_TexCoord0).rgb, shade.rgb, dim);
    c += (hash(gl_FragCoord.xy) + hash(gl_FragCoord.xy + 71.7) - 1.0) * grain / 255.0;
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * qt_Opacity;
}
