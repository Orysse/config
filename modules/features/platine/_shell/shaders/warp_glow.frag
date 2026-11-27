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
// Mig 085: each pixel keeps the brightest of its neighbours along the zoom direction, so the
// sticks leave streaks pointing out from the centre.
void main() {
    vec2 uv = warped();
    vec2 d = uv - qt_TexCoord0;
    d = length(d) > 1e-7 ? normalize(d) * texel : vec2(0.0);
    vec3 c = texture(prev, uv).rgb;
    c = max(c, texture(prev, uv - d).rgb * 0.9);
    c = max(c, texture(prev, uv + d).rgb * 0.97);
    c = max(c, texture(prev, uv + 2.0 * d).rgb * 0.97);
    c = max(c, texture(prev, uv + 3.0 * d).rgb * 0.9);
    fragColor = over(fade(c * 0.92, decay));
}
