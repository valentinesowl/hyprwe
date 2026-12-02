// mist.frag — fog around a window, analytically: no blur pyramid, no 8-bit layers.
// Intensity is a function of the signed distance d to the window's rounded rect:
//   outside  (d > 0): flat for `spread` px, then a gaussian tail (sigmaOut)
//   inside   (d < 0): a gaussian tail under the (translucent) window (sigmaIn)
// Output is premultiplied and dithered (interleaved gradient noise, ±0.5 LSB), so a
// long shallow gradient over a flat dark surface shows no steps.
// fadeTop: above the window top the tail is short, so the light stays out of the band.
// Build: /usr/lib/qt6/bin/qsb --qt6 -o mist.frag.qsb mist.frag
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 rectv;      // window rect in item pixels: x, y, w, h
    vec2 sizev;      // item size in pixels
    vec4 tone;       // colour (straight alpha)
    float radius;    // window corner radius
    float spread;
    float sigmaOut;
    float sigmaIn;
    float strength;
    float fadeTop;   // > 0: sigma (px) of the tail above the window's top edge
    float outGain;   // strength outside the window (the gap shows it uncovered; inside
                     // the translucent window dims it) — < 1 keeps the rim from glaring
    float aspect;    // > 0: vertical distances count `aspect` times more (an ellipse of
                     // fog: wide sideways, short vertically); 0 = round
};

float sdRoundBox(vec2 p, vec2 halfSize, float r) {
    vec2 q = abs(p) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    float k = aspect > 0.0 ? aspect : 1.0;
    vec2 p = qt_TexCoord0 * sizev;
    vec2 c = rectv.xy + rectv.zw * 0.5;
    vec2 q = p - c;
    q.y *= k;
    float d = sdRoundBox(q, vec2(rectv.z, rectv.w * k) * 0.5, radius);

    float a;
    if (d >= 0.0) {
        float t = max(d - spread, 0.0) / sigmaOut;
        a = outGain * exp(-0.5 * t * t);
    } else {
        float t = d / sigmaIn;
        a = exp(-0.5 * t * t);
    }
    // upward, above the window's top edge, the tail is short (fadeTop px sigma) so the
    // light barely reaches into the band; inside the window nothing changes
    if (fadeTop > 0.0 && p.y < rectv.y) {
        float u = (rectv.y - p.y) / fadeTop;
        a = min(a, exp(-0.5 * u * u));
    }
    a *= strength * tone.a * qt_Opacity;

    float n = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
    // dither only where there is fog: noise on empty pixels was a full-screen 1-LSB
    // grain that popped off when the item hid
    if (a > 0.5 / 255.0) a = clamp(a + (n - 0.5) / 255.0, 0.0, 1.0); else a = 0.0;
    fragColor = vec4(tone.rgb * a, a);
}
