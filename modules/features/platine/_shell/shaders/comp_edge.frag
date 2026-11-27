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
// Neon outlines: the picture minus its blur, amplified. Edges trimmed like the original.
void main() {
    vec2 uv = 0.05 + 0.9 * qt_TexCoord0;
    vec3 c = abs(textureLod(src, uv, 2.0).rgb - texture(src, uv).rgb) * 8.0;
    c = mix(c, c.r * accent.rgb * 1.6, tint);
    fragColor = vec4(c, 1.0) * qt_Opacity;
}
