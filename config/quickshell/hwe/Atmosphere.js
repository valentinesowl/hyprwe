.pragma library

// The shader never picks a colour. Each light source draws from the theme's
// semantic palette, including when a user borrows a mood for their own theme.
// ms controls title transitions. Only profiles with a period (ms) move the focus light.
const profiles = {
    off:      { mode: 0,  ms: 400, key: "accent",    fill: "accent",   face: "Sans Serif" },
    void:     { mode: 1,  ms: 840, period: 42000, key: "cyan",      fill: "blue",     face: "Noto Sans", caps: true, weight: 100, styleName: "Thin", axes: { wght: 135 }, spacing: .22, scale: .94 },
    neon:     { mode: 2,  ms: 300, period: 21000, key: "accent",    fill: "cyan",     face: "Noto Sans ExtraCondensed", caps: true, italic: true, weight: 900, scale: 1.24 },
    garden:   { mode: 3,  ms: 760, period: 26000, glint: "yellow", key: "yellow",    fill: "accent",   face: "Noto Serif", italic: true, spacing: -.06 },
    frost:    { mode: 4,  ms: 640, key: "fg_white",  fill: "accent",   face: "Electrolize", fallback: "GeistMono Nerd Font", caps: true, spacing: .12, scale: .86 },
    mono:     { mode: 5,  ms: 200, key: "fg_white",  fill: "fg_dim",   face: "GeistMono Nerd Font", weight: 700, spacing: -.08 },
    rust:     { mode: 6,  ms: 410, key: "yellow",    fill: "accent",   face: "Alfa Slab One", fallback: "Noto Serif", fallbackWeight: 900, caps: true, scale: .86 },
    ember:    { mode: 7,  ms: 930, period: 16000, key: "red",       fill: "yellow",   face: "Liberation Serif", scale: 1.13, spacing: -.04 },
    default:  { mode: 8,  ms: 600, period: 32000, glint: "accent", key: "accent",    fill: "yellow",   face: "Noto Serif", weight: 700, scale: .84, spacing: -.02 },
    amethyst: { mode: 9,  ms: 740, period: 24000, key: "accent",    fill: "blue",     face: "Liberation Serif", caps: true, scale: .63, spacing: .12 },
    mocha:    { mode: 10, ms: 660, key: "accent",    fill: "blue",     face: "Noto Sans", weight: 600, spacing: -.07 },
    paper:    { mode: 11, ms: 280, key: "accent",    fill: "fg_dim",   face: "Liberation Serif", weight: 700 },
    linen:    { mode: 12, ms: 720, key: "yellow",    fill: "accent",   face: "iMWritingMono Nerd Font", italic: true, spacing: -.08 }
};

// Focus light in the existing gaps. Sigma controls the falloff in pixels.
// Optional side and edge colours follow the wallpaper highlights. A corner
// bias brings the two pools together without changing window geometry.
const rims = {
    neon:     { sigma: 3.2, strength: .48, edge: "top",    corner: .83, outer: true, sideGain: .72, edgeGain: .69 },
    garden:   { sigma: 3.4, strength: .54, edge: "top",    side: "accent", edgeTone: "yellow", sideGain: .34, edgeGain: .54 },
    frost:    { sigma: 2.7, strength: .58, edge: "top",    shadow: .66, tone: "blue", edgeTone: "fg_white", side: "cyan" },
    rust:     { sigma: 3.0, strength: .61, edge: "top",    shadow: .63, edgeTone: "orange", sideGain: .4 },
    ember:    { sigma: 3.6, strength: .56, edge: "bottom", shadow: .62, tone: "red", corner: .7, edgeGain: .59 },
    default:  { sigma: 2.6, strength: .76, edge: "top",    shadow: .66, tone: "accent_soft", edgeTone: "red", sideGain: .48 },
    amethyst: { sigma: 3.8, strength: .43, edge: "top",    corner: .68, outer: true, sideGain: .49, edgeGain: .45 },
    mocha:    { sigma: 4.5, strength: .32, edge: "top",    corner: .52, outer: true, edgeTone: "accent", side: "blue" },
    paper:    { sigma: 2.1, strength: .66, edge: "top",    sideGain: .21, edgeGain: .18 },
    linen:    { sigma: 4.1, strength: .4,  edge: "bottom", tone: "fg_dim", side: "fg_dim", edgeTone: "orange", outer: true }
};

function rim(name) {
    return Object.prototype.hasOwnProperty.call(rims, name) ? rims[name] : null;
}

function profile(name) {
    return Object.prototype.hasOwnProperty.call(profiles, name) ? profiles[name] : profiles.off;
}

function fileUrl(path) {
    return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : "";
}

// 24 x 14 samples, after centre cropping to this screen's aspect ratio.
// Give broad highlights more weight than bright pixels near the edge.
function sample(text) {
    const levels = [];
    let peak = -1, x = .6, y = .25;
    for (const line of text.split("\n")) {
        const match = /^(\d+),(\d+):\s*\(([\d.]+)/.exec(line);
        if (!match) continue;
        const u = (+match[1] + .5) / 24, v = (+match[2] + .5) / 14;
        levels[+match[2] * 24 + +match[1]] = +match[3];
        const weight = +match[3] * (1 - .65 * (u - .62) ** 2 - .48 * (v - .38) ** 2);
        if (weight > peak) { peak = weight; x = u; y = v; }
    }
    return { x, y, levels };
}

// Find the brightest short stretch on this particular edge of the focused
// window. Coordinates are fractions of the screen and already centre-cropped.
function reflection(levels, x, y, dx, dy) {
    let peak = 0, at = .5;
    for (let i = 12; i <= 88; i += 2) {
        const u = Math.max(0, Math.min(23, Math.floor(24 * (x + dx * i / 100))));
        const v = Math.max(0, Math.min(13, Math.floor(14 * (y + dy * i / 100))));
        const value = levels[v * 24 + u] * (1 - Math.abs(i - 50) * .004);
        if (value > peak) { peak = value; at = i / 100; }
    }
    return at;
}
