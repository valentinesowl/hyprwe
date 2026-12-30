// mist.frag — fog around a window, analytically: no blur pyramid, no 8-bit layers.
// Intensity is a function of the signed distance d to the window's rounded rect:
//   outside  (d > 0): flat for `spread` px, then a gaussian tail (sigmaOut)
//   inside   (d < 0): a gaussian tail under the (translucent) window (sigmaIn)
// Output is premultiplied and dithered (interleaved gradient noise, ±0.5 LSB), so a
// long shallow gradient over a flat dark surface shows no steps.
// fadeTop: above the window top the tail is short, so the light stays out of the band.
// Build: /usr/lib/qt6/bin/qsb --qt6 -o mist.frag.qsb mist.frag
// Neon only: /usr/lib/qt6/bin/qsb --qt6 -D NEON -o mist-neon.frag.qsb mist.frag
// Other moving rims: /usr/lib/qt6/bin/qsb --qt6 -D FLOW -o mist-focus.frag.qsb mist.frag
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
#ifdef NEON
    vec2 axis;
    vec4 cool;
#elif defined(FLOW)
    float phase;
    float mood;
    vec4 secondary;
#endif
};

float sdRoundBox(vec2 p, vec2 halfSize, float r) {
    vec2 q = abs(p) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

#ifdef FLOW
// Smooth periodic fields on the window plane. Sampling both axes keeps
// the light continuous across the rounded corners, even on a narrow tile.
// Return straight colour and a local multiplier for the existing falloff.
vec4 focusLight(vec2 uv) {
    float x = uv.x, y = uv.y, t = phase;
    vec3 base = tone.rgb, light = secondary.rgb;
    int m = int(mood);
    if (m == 1) { // Void: two diffuse layers of mist slipping past one another.
        float wind = sin(4.2*x + 3.1*y - t + .65*sin(5.*y + t));
        float haze = .65*wind + .35*sin(7.*x - 5.*y + t);
        float veil = smoothstep(-.7, .82, haze);
        return vec4(mix(base, light, .82 - .78*veil), .58 + 1.3*veil);
    }
    if (m == 3) { // Garden: overlapping leaves sway about fixed stems.
        float a = 19.*x + 12.*y + 1.35*sin(2.*t + 4.*y);
        float b = 11.*x - 17.*y + 1.1*sin(3.*t + x*5. + 1.);
        float sun = smoothstep(-.25, .92, .54*sin(a) + .46*cos(b));
        sun *= .7 + .3*cos(t + 6.*x - 3.*y);
        vec3 gold = mix(light, vec3(1., .98, .83), .35);
        return vec4(mix(base, gold, .96*sun), .77 + .78*sun);
    }
    if (m == 7) { // Ember: a bank of coals, warmer and deeper near the foot.
        float heat = .5 - .5*cos(t + .85*sin(5.*x + 1.3*y) - y);
        heat = heat*(.53 + .47*smoothstep(-.5, .45, y));
        vec3 amber = mix(light, vec3(1.,.75,.43), .72);
        return vec4(mix(base, amber, heat), .61 + .97*heat);
    }
    if (m == 9) { // Amethyst: adjacent planes catch the light in succession.
        float plane = 6.*x - 4.5*y;
        float facet = abs(fract(1.7*x + 1.2*y + .11*sin(t)) - .5);
        float tilt = .5 + .5*cos(plane + 3.*facet - t);
        float flash = smoothstep(.71, 1., tilt);
        vec3 crystal = mix(base, light, smoothstep(.33, .85, tilt));
        return vec4(mix(crystal, vec3(.79,.99,1.), .7*flash), .68 + .47*tilt + .72*flash);
    }
    // Crimson: broad folds in scarlet velvet, no contrasting highlight.
    float fold = sin(6.*x - 3.*y - t + 1.1*sin(3.*y + t));
    float nap = .66*fold + .34*cos(9.*y + 3.*x + t);
    float crest = smoothstep(-.75, .85, nap);
    return vec4(mix(base, light, .92*crest), .48 + .9*crest);
}
#endif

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

#ifdef FLOW
    // Skip the centre of the window and the transparent tail.
    if (a < .35 / 255.) { fragColor = vec4(0.); return; }
    vec4 glow = focusLight(q / max(rectv.zw, vec2(1.)));
    a *= glow.a;
#endif
    float n = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
    // dither only where there is fog: noise on empty pixels was a full-screen 1-LSB
    // grain that popped off when the item hid
    if (a > 0.5 / 255.0) a = clamp(a + (n - 0.5) / 255.0, 0.0, 1.0); else a = 0.0;
#ifdef NEON
    // A broad two-colour gradient around the rounded rect. Rotate the
    // direction, keeping the alpha envelope and the geometry stationary.
    if (a == 0.) { fragColor = vec4(0.); return; }
    vec2 v = q / max(rectv.zw, vec2(1.));
    float sweep = dot(axis, v) * inversesqrt(max(dot(v,v), .0001));
    float w = smoothstep(-.85, .85, sweep);
    // Take the short route through violet so the two lights never mix to grey.
    vec3 violet = vec3(tone.r * .66, tone.g, cool.b);
    vec3 colour = mix(tone.rgb, violet, smoothstep(0., .55, w));
    colour = mix(colour, cool.rgb, smoothstep(.45, 1., w));
    fragColor = vec4(colour * a, a);
#elif defined(FLOW)
    fragColor = vec4(glow.rgb * a, a);
#else
    fragColor = vec4(tone.rgb * a, a);
#endif
}
