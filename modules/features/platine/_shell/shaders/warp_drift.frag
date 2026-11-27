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
// Glowsticks: a slow turn and zoom with a little sway; the trails fade slowly.
void main() {
    vec2 uv = warped();
    uv += 0.0005 * vec2(sin(time * 1.3 + uv.y * 12.0), cos(time * 1.1 + uv.x * 12.0));
    fragColor = over(fade(texture(prev, uv).rgb, decay));
}
