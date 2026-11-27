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
    vec2 center; // 444: the point the first tile turns around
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
// 444: the screen is a 6 x 2.8 grid of tiles; every tile but the first shows the first one,
// mirrored on alternate rows and columns (a kaleidoscope of tiles). The first tile turns fast
// around a wandering centre. Fast fade: 0.85 and a step down.
void main() {
    vec2 uv = qt_TexCoord0, n = vec2(6.0, 2.8);
    vec2 seg = floor(uv * n);
    bool xsw = mod(seg.x + (mod(seg.y, 2.0) == 0.0 ? 1.0 : 0.0), 2.0) == 0.0;
    bool ysw = mod(seg.y, 2.0) == 0.0;
    vec2 o = uv - seg / n;
    if (xsw) o.x = 1.0 / n.x - o.x;
    if (ysw) o.y = 1.0 / n.y - o.y;
    vec2 p;
    if (seg.x + seg.y > 0.0)
        p = o;
    else {
        vec2 d = (uv - center) / zoom;
        p = center + mat2(cos(rot), -sin(rot), sin(rot), cos(rot)) * d;
    }
    vec3 c = texture(prev, p).rgb * 0.85 - 0.022;
    fragColor = over(max(c, 0.0));
}
