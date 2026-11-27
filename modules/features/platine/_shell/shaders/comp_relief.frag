#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 accent;
    float tint;  // 0: the preset's own colours, 1: the album's accent
    vec2 texel;
};
layout(binding = 1) uniform sampler2D src; // the feedback picture, mipmapped: lower levels blur
// Relief: the picture (with two blurs) read as a height map and lit from one side.
float height(vec2 p) {
    return texture(src, p).r + 0.3 * textureLod(src, p, 1.5).r + 0.1 * textureLod(src, p, 3.5).r;
}
void main() {
    vec2 uv = qt_TexCoord0, dx = vec2(texel.x * 1.5, 0.0), dy = vec2(0.0, texel.y * 1.5);
    vec3 n = vec3(height(uv + dx) - height(uv - dx), height(uv + dy) - height(uv - dy), 0.08);
    float l = clamp(dot(normalize(n), vec3(0.9070111, -0.3930381, 0.1511685)), 0.0, 1.0);
    fragColor = vec4(mix(vec3(1.95, 1.35, 0.9), accent.rgb * 1.8, tint) * l, 1.0) * qt_Opacity;
}
