#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float decay; // per-frame fade
    float zoom;  // > 1 pulls the picture outwards
    float rot;   // radians per frame
    vec2 texel;  // 1 / size
};
layout(binding = 1) uniform sampler2D prev; // last frame
layout(binding = 2) uniform sampler2D wave; // this frame's sticks, premultiplied

// 8-bit buffers: also subtract a step, or dim pixels never reach black.
vec3 fade(vec3 c, float d) { return max(c * d - 1.0 / 255.0, 0.0); }
vec2 warped() {
    vec2 p = qt_TexCoord0 - 0.5;
    return mat2(cos(rot), -sin(rot), sin(rot), cos(rot)) * p / zoom + 0.5;
}
vec4 over(vec3 c) {
    vec4 w = texture(wave, qt_TexCoord0);
    return vec4(c * (1.0 - w.a) + w.rgb, 1.0) * qt_Opacity;
}
// Mig 014: a fast zoom where every pixel gets strong noise, then a hard contrast on one channel:
// dark areas turn to sparse specks flying outwards, bright ones to dithered white.
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void main() {
    vec2 f = gl_FragCoord.xy + fract(time * 7.13) * vec2(113.0, 71.0);
    vec4 n = vec4(hash(f), hash(f + 17.3), hash(f + 41.9), hash(f + 83.1)) * 2.0 - 1.0;
    float rad = length(qt_TexCoord0 - 0.5) * 1.414;
    float v = texture(prev, warped() + n.zw * texel * 0.5).r + (0.59 - 0.2 * rad) * n.x;
    v = clamp((v - 0.5) * 3.0 + 0.25, 0.0, 1.0);
    fragColor = over(vec3(v * decay));
}
