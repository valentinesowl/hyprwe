// cloud.frag — a radial condensation of fog (LANGUAGE.md §5: plateau ±180px, gone by
// ±450px). Elliptical: every line of equal density is an ellipse, so the cloud has no
// straight side anywhere. Dense inside r0 (in normalised radius), smooth to zero at 1.
// Premultiplied, dithered.
// Build: /usr/lib/qt6/bin/qsb --qt6 -o cloud.frag.qsb cloud.frag
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 sizev;      // item size in pixels
    vec2 centerv;    // cloud centre in item pixels
    vec2 radiiv;     // radii where density reaches zero (x, y)
    vec4 tone;
    float plateau;   // normalised radius of the dense core (0..1)
    float strength;
};

void main() {
    vec2 p = qt_TexCoord0 * sizev;
    float r = length((p - centerv) / radiiv);
    float a = 1.0 - smoothstep(plateau, 1.0, r);
    a *= strength * tone.a * qt_Opacity;
    float n = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
    // dither only where there is fog: noise on empty pixels was a full-screen 1-LSB
    // grain that popped off when the item hid
    if (a > 0.5 / 255.0) a = clamp(a + (n - 0.5) / 255.0, 0.0, 1.0); else a = 0.0;
    fragColor = vec4(tone.rgb * a, a);
}
