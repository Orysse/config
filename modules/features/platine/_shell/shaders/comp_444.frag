#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 accent;
    float tint;  // 0: the preset's own colours, 1: the album's accent
    vec2 texel;
    float phase; // 444: the mids, integrated
};
layout(binding = 1) uniform sampler2D src; // the feedback picture, mipmapped: lower levels blur
// 444: the picture blended with its mirror, two glows (near and wide) on both, and the whole
// tinted by slow colour noise moving with the mids.
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
               mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void main() {
    vec2 uv = qt_TexCoord0, m = vec2(1.0 - uv.x, uv.y);
    vec3 c = mix(texture(src, (uv - 0.5) * 0.98 + 0.5).rgb, texture(src, (m - 0.5) * 0.98 + 0.5).rgb, 0.2);
    c += textureLod(src, uv, 4.5).rgb + textureLod(src, m, 4.5).rgb;
    c += textureLod(src, uv, 1.5).rgb + textureLod(src, m, 1.5).rgb;
    vec3 q = vec3(uv * 8.0, phase);
    vec3 tintNoise = vec3(noise(q), noise(q + 17.0), noise(q + 41.0));
    c *= tintNoise * 2.0;
    fragColor = vec4(mix(c, c.r * accent.rgb * 1.6, tint), 1.0) * qt_Opacity;
}
