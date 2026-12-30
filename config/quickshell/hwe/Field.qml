pragma ComponentBehavior: Bound
// Field.qml — the single fog field of one screen (LANGUAGE.md §8.1).
// Bottom layer, full screen, under every window: wallpaper → band fog → mist in the
// gaps around the focused window → band content. Windows cover the rest, so fog is
// only ever seen in pixels nobody else owns.
import QtQuick
import QtQuick.Effects
import "Atmosphere.js" as Air
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: field
    required property var modelData
    required property var theme
    required property var levels
    required property var picker          // its query sits on this line when open here
    property bool quiet: false            // do not disturb (shell.qml): the QUIET word shows it
    signal quietOff()                     // a click on that word
    screen: modelData
    readonly property real pickGap: picker && picker.visible && picker.screen === modelData ? picker.gap : 0

    // a notification from the shell's server (shell.qml) → told on this screen's line
    function post(it) { notice.post(it) }
    function withdraw(it) { notice.withdraw(it) }
    function stash(it) { notice.stash(it) }          // carried over a reload: a bead, untold
    function answer() { notice.answer() }            // Super+Enter: the notice's underlined word
    // long work on the line (§5 «Прогресс»): `hwe update` reports here
    function progress(label, pct) { progressBar.set(label, pct) }
    function progressDone(text) { progressBar.finish(text) }

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "hwe-fog"
    color: theme.bgDark
    mask: Region { item: band }          // input only over the band; desktop stays inert

    readonly property int bandH: 30
    // the line yields to the icons: its right end sits before the leftmost of them
    // (never further right than the classic 180px from the edge) and glides as the
    // group grows — beads and the notice light ride this end
    readonly property real lineEndTarget: Math.min(width - 180, rightRow.x - 26)
    property real lineEnd: lineEndTarget
    Behavior on lineEnd { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

    // application menus (tray, NetworkManager) in the fog language: real popups whose
    // parent is this field — the window that receives the click (a grabbing popup needs
    // a parent that just got input)
    FogMenu {
        id: fogMenu
        theme: field.theme
        host: field
        bandH: field.bandH
    }
    readonly property var mon: Hyprland.monitorFor(modelData)
    // `hwe wall` points this link at the picture (~/.config/hypr is the repo's config/hypr)
    readonly property string wallPath: Quickshell.env("HOME") + "/.config/hypr/assets/current.wall"
    // resolved target of the symlink: a new path = a new wallpaper (theme switch, hwe wall)
    property string wallReal: ""
    // the picture on screen. A new one is never cut in: the old fades out to the fog's
    // ground (wallOp → 0), the source is swapped there, and the new one fades in once it
    // has loaded (onStatusChanged below) — also the first picture of a session
    property string wallShown: ""
    property real wallOp: 0
    Behavior on wallOp {
        NumberAnimation {
            duration: field.wallShown === field.wallReal ? 700 : 400
            easing.type: Easing.InOutQuad
        }
    }
    onWallRealChanged: {
        if (!wallReal || wallReal === wallShown) return
        if (!wallShown || wallOp === 0) wallShown = wallReal   // nothing on screen to fade out
        else wallOp = 0                                        // out first; swapped at the bottom
    }
    onWallOpChanged: if (wallOp === 0 && wallReal && wallReal !== wallShown) wallShown = wallReal
    function wallLoaded(status) {
        // Error too: the ground comes back rather than staying dark
        if (status === Image.Ready || status === Image.Error) wallOp = 1
    }
    readonly property bool wallMoves: /\.gif$/i.test(wallShown)
    onWallShownChanged: if (wallShown) lumProbe.running = true
    // the density map follows the picture actually shown (§6)
    Binding { target: Density; property: "wall"; value: field.wallShown }
    Binding { target: Density; property: "w"; value: field.width; when: field.width > 0 }
    Binding { target: Density; property: "h"; value: field.height; when: field.height > 0 }
    Process {
        id: wallProbe
        command: ["readlink", "-f", field.wallPath]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) field.wallReal = p } }
    }
    Timer { interval: 1500; running: true; repeat: true; triggeredOnStart: true; onTriggered: wallProbe.running = true }

    // live compositor geometry (ground truth, not the theme's numbers)
    property int gapIn: 5
    property int gapOut: 8
    property int rounding: 8
    // wallpaper luminance → veil strength (§6: hf = min(.4, √lum·.7))
    property real lum: 0.1
    readonly property real hf: Math.min(0.4, Math.sqrt(lum) * 0.7)

    function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // ───────────────────────────── wallpaper
    // A light fog (linen, paper) lies over the whole picture, under the windows too, so
    // a translucent window shows the fogged picture, not the bare one. One layer, so the band and gap blur take the
    // fogged picture as their source (no bare picture in the gaps).
    Item {
        id: wall
        anchors.fill: parent
        layer.enabled: true
        // the ground a picture fades out to and in from: the layer stays opaque, so
        // the band blur and the mist fade with the picture instead of turning hollow
        Rectangle { anchors.fill: parent; color: field.theme.bgDark }
        Image {
            anchors.fill: parent
            visible: !field.wallMoves
            opacity: field.wallOp
            source: field.wallShown && !field.wallMoves ? Air.fileUrl(field.wallShown) : ""
            fillMode: Image.PreserveAspectCrop
            cache: false
            smooth: true
            onStatusChanged: if (source != "") field.wallLoaded(status)
        }
        // an animated wallpaper (mono's GIF) keeps moving under the fog
        AnimatedImage {
            anchors.fill: parent
            visible: field.wallMoves
            opacity: field.wallOp
            source: field.wallShown && field.wallMoves ? Air.fileUrl(field.wallShown) : ""
            playing: visible
            fillMode: Image.PreserveAspectCrop
            cache: false
            smooth: true
            onStatusChanged: if (source != "") field.wallLoaded(status)
        }
        Rectangle {
            anchors.fill: parent
            color: field.theme.bgDark
            opacity: field.theme.darkFog ? 0 : 0.55
            Behavior on opacity { NumberAnimation { duration: 700 } }
        }
    }

    // Separate from the cached wallpaper so a moving light never invalidates
    // either blur source. The desktop settles when windows cover the workspace.
    Atmosphere {
        id: air
        anchors.fill: parent
        desktop: true
        path: field.wallShown
        colours: field.theme.sem
        mood: field.theme.atmosphere
        readonly property bool empty: field.mon?.activeWorkspace?.toplevels.values.length === 0
        animate: empty && field.theme.motion && !field.pickGap && !field.wallMoves
        opacity: field.wallOp * (empty ? 1 : .55)
    }

    // ───────────────────────────── band fog: blur (masked, no edge) + tint
    Item {
        id: bandMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle {
            width: parent.width; height: 34
            gradient: Gradient {
                GradientStop { position: 0.0;  color: "white" }
                GradientStop { position: 0.35; color: "white" }
                GradientStop { position: 1.0;  color: "transparent" }
            }
        }
    }
    MultiEffect {
        anchors.fill: wall
        source: wall
        autoPaddingEnabled: false
        blurEnabled: true; blur: 1.0; blurMax: 32
        maskEnabled: true; maskSource: bandMask
        maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
    }
    Rectangle {
        width: parent.width; height: 34
        gradient: Gradient {
            GradientStop { position: 0.0; color: field.rgba(field.theme.bgDark, 0.55) }
            GradientStop { position: 1.0; color: field.rgba(field.theme.bgDark, 0.0) }
        }
    }

    // The preview and band meet on the current fog colour even when
    // browsing a light theme from a dark desktop, or the other way round.
    Rectangle {
        width: parent.width; height: field.bandH
        opacity: field.pickGap && field.picker.scenic ? field.picker.fade : 0
        gradient: Gradient {
            GradientStop { position: 0; color: field.rgba(field.theme.bgDark, .26) }
            GradientStop { position: 1; color: field.theme.bgDark }
        }
    }

    // ───────────────────────────── mist around the focused window
    // A ring never moves: on focus change the old one dissolves in place and a new
    // one condenses at the new window (700ms). Rings live in a model so that the
    // blur mask, the veil and the light all share one lifetime.
    ListModel { id: rings }
    property string curKey: ""

    // Mist belongs to a window that STANDS. It condenses only once Hyprland's own
    // animation has put the window in place (`settle`), and leaves at the speed the
    // window leaves (`fade`): a workspace switch drops it at once, a re-tile quickly,
    // a plain focus change crossfades in place (700ms).
    function setFocus(r, settle, fade) {
        const key = r ? [r.x, r.y, r.w, r.h].join(",") : "";
        if (key === curKey) return;
        curKey = key;
        drop(fade);
        if (r) rings.append({ rx: r.x, ry: r.y, rw: r.w, rh: r.h, alive: true, gone: false, delay: settle, fade: 700 });
    }
    // fade 0 = gone this frame — including rings already fading out (focus-to-nothing
    // arrives just before the workspace event and starts a slow fade first)
    function drop(fade) {
        for (let i = 0; i < rings.count; i++) {
            if (fade === 0) { rings.setProperty(i, "gone", true); continue }
            if (!rings.get(i).alive) continue;
            rings.setProperty(i, "fade", fade);
            rings.setProperty(i, "alive", false);
        }
        reap.restart();
    }
    Timer {
        id: reap; interval: 1000
        onTriggered: { for (let i = rings.count - 1; i >= 0; i--) if (!rings.get(i).alive) rings.remove(i) }
    }

    // Hyprland's own animation durations (speed is in 100ms units), so the mist
    // waits exactly as long as the user's config makes windows travel.
    property int msIn: 500
    property int msMove: 400
    property int msWs: 500
    Process {
        running: true
        command: ["hyprctl", "-j", "animations"]
        stdout: StdioCollector {
            onStreamFinished: {
                let a, bz; try { [a, bz] = JSON.parse(text) } catch (e) { return }
                const by = {}, curve = {};
                for (const x of a) by[x.name] = x;
                for (const b of bz) curve[b.name] = b;
                // Time share after which the window has covered 99% of its way: the
                // curves are front-loaded, so mist may start long before the anim ends.
                const near = (name) => {
                    const c = curve[name];
                    if (!c) return 1;
                    const f = (p0, p1, s) => 3 * (1 - s) * (1 - s) * s * p0 + 3 * (1 - s) * s * s * p1 + s * s * s;
                    for (let s = 0; s <= 1; s += 0.002) if (f(c.Y0, c.Y1, s) >= 0.99) return f(c.X0, c.X1, s);
                    return 1;
                };
                // an unset node inherits its parent (windowsIn → windows → global)
                const ms = (...names) => {
                    for (const n of names) {
                        const x = by[n];
                        if (x && x.overridden) return x.enabled ? Math.round(x.speed * 100 * near(x.bezier)) : 0;
                    }
                    return 0;
                };
                field.msIn = ms("windowsIn", "windows", "global");
                field.msMove = ms("windowsMove", "windows", "global");
                field.msWs = ms("workspacesIn", "workspaces", "global");
            }
        }
    }

    // Let urgency own the entire ring. Void and Mono keep the broad haze.
    readonly property var rim: hazeUrgent ? null : Air.rim(theme.atmosphere)

    // One phase for the whole monitor, including across focus changes.
    // Pause on an empty workspace, in the picker and for urgent windows.
    readonly property int flowPeriod: theme.motion && !hazeUrgent ? (air.profile.period ?? 0) : 0
    Timer {
        id: flow
        interval: 80
        repeat: true
        running: field.flowPeriod > 0 && field.visible && field.curKey !== ""
                 && !(field.picker?.visible && field.picker.screen === field.modelData)
        property real phase: 0
        property double last: 0
        readonly property vector2d axis: Qt.vector2d(Math.sin(phase), -Math.cos(phase))
        onRunningChanged: last = Date.now()
        onTriggered: {
            if (!field.flowPeriod) return;
            const now = Date.now();
            const elapsed = Math.min(200, Math.max(0, now - last));
            last = now;
            phase = (phase + elapsed * 2 * Math.PI / field.flowPeriod) % (2 * Math.PI);
        }
    }

    // A soft frame around a window rect: a bordered rounded rect, blurred.
    component Halo: Item {
        id: h
        required property real rx
        required property real ry
        required property real rw
        required property real rh
        required property bool alive
        required property int delay
        required property int fade
        required property bool gone
        visible: !gone
        property bool reflect: false
        readonly property bool flowing: reflect && field.flowPeriod > 0
        readonly property bool neon: flowing && field.theme.atmosphere === "neon"
        property real spread: 6       // flat reach beyond the window edge
        property real sigmaOut: 24    // gaussian tail outward (into the gaps)
        property real sigmaIn: 28     // gaussian tail inward (under the window)
        property real strength: 1
        property real fadeTop: 0
        property real outGain: 1
        property color tone: "white"
        Behavior on tone { ColorAnimation { duration: 700; easing.type: Easing.InOutQuad } }
        property bool shown: false
        Timer { interval: Math.max(1, h.delay); running: true; onTriggered: h.shown = true }
        anchors.fill: parent
        opacity: shown && alive ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: h.fade; easing.type: Easing.InOutQuad } }
        // the shader runs only over the rect grown by its tails, not the whole screen
        ShaderEffect {
            readonly property real pad: h.spread + 4 * h.sigmaOut
            x: h.rx - pad; y: h.ry - pad
            width: h.rw + 2 * pad; height: h.rh + 2 * pad
            property vector4d rectv: Qt.vector4d(pad, pad, h.rw, h.rh)
            property vector2d sizev: Qt.vector2d(width, height)
            property color tone: h.tone
            property real radius: field.rounding
            property real spread: h.spread
            property real sigmaOut: h.sigmaOut
            property real sigmaIn: h.sigmaIn
            property real strength: h.strength
            property real fadeTop: h.fadeTop
            property real outGain: h.outGain
            property real aspect: 0
            property vector2d axis: h.neon ? flow.axis : Qt.vector2d(0, 0)
            property color cool: air.fill
            property real phase: h.flowing && !h.neon ? flow.phase : 0
            property real mood: air.profile.mode
            property color secondary: field.theme.col(air.profile.glint, air.fill)
            fragmentShader: Qt.resolvedUrl(h.neon ? "mist-neon.frag.qsb"
                                           : h.flowing ? "mist-focus.frag.qsb" : "mist.frag.qsb")
        }
        // Two soft reflections on the focused window. Their position follows
        // the light in the wallpaper. Urgency always owns the whole halo.
        Repeater {
            model: h.reflect && air.visible && !field.hazeUrgent ? 2 : 0
            ShaderEffect {
                required property int index
                readonly property bool side: index === 0
                readonly property var rim: field.rim
                readonly property bool rightEdge: (h.rx + h.rw / 2 <= field.width / 2) !== !!rim?.outer
                readonly property bool bottomEdge: rim ? rim.edge === "bottom" : h.ry + h.rh / 2 <= field.height / 2
                readonly property real edgeX: h.rx + (rightEdge ? h.rw : 0)
                readonly property real edgeY: h.ry + (bottomEdge ? h.rh : 0)
                readonly property real highlight: Air.reflection(air.light.levels,
                    (side ? edgeX : h.rx) / field.width, (side ? h.ry : edgeY) / field.height,
                    side ? 0 : h.rw / field.width, side ? h.rh / field.height : 0)
                readonly property real corner: (side ? bottomEdge : rightEdge) ? .94 : .06
                readonly property real at: highlight + (corner - highlight) * (rim?.corner ?? 0)
                width: side ? 72 : h.rw * .72
                height: side ? h.rh * .68 : 60
                x: (side ? edgeX : h.rx + at * h.rw) - width / 2
                y: (side ? h.ry + at * h.rh : edgeY) - height / 2
                property vector2d sizev: Qt.vector2d(width, height)
                property vector2d centerv: Qt.vector2d(width / 2, height / 2)
                property vector2d radiiv: centerv
                property color tone: side ? field.theme.col(rim?.side, air.key)
                                          : field.theme.col(rim?.edgeTone, air.fill)
                property real plateau: 0
                // Only Neon dims the stationary highlights. The other five profiles
                // vary their colour and intensity in mist-focus, beneath the reflections.
                property real strength: ((side ? rim?.sideGain : rim?.edgeGain) ?? .32) * (h.neon ? .43 : 1)
                fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
            }
        }
    }

    Item {
        id: ringMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Repeater { model: rings; Halo { spread: field.gapOut + 4; sigmaOut: 26; sigmaIn: 22 } }
    }

    // Everything of the mist fades out toward the band: it never lies on the bar,
    // and the hand-over is a gradient, not a cut (§8.1 — no seam). The fade is long —
    // from the band's middle to past the gap: over the 8px gap alone the halo above a
    // window read as cut off at the band's edge.
    Item {
        id: belowBand
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle {
            id: belowGrad
            anchors.fill: parent
            readonly property real hh: Math.max(1, field.height)
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: field.bandH * 0.4 / belowGrad.hh; color: "transparent" }
                GradientStop { position: field.bandH / belowGrad.hh; color: Qt.rgba(1, 1, 1, 0.45) }
                GradientStop { position: (field.bandH + field.gapOut + 10) / belowGrad.hh; color: "white" }
                GradientStop { position: 1.0; color: "white" }
            }
        }
    }

    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true; maskSource: belowBand
            maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
        }

        // blur 9px in the gaps
        MultiEffect {
            anchors.fill: parent
            source: wall
            autoPaddingEnabled: false
            blurEnabled: true; blur: 1.0; blurMax: 20
            maskEnabled: true; maskSource: ringMask
            maskThresholdMin: 0.5; maskSpreadAtMin: 1.0
        }
        // veil of fog colour, strength from the wallpaper's luminance
        Repeater {
            model: rings
            Halo {
                spread: field.gapOut + 4; sigmaOut: 26; sigmaIn: 22
                tone: field.theme.bgDark
                strength: Math.max(field.hf, field.rim?.shadow ?? 0)
            }
        }
        // A shorter falloff keeps the light against the active
        // window, leaving a dark strip before the neighbouring window.
        Repeater {
            model: rings
            Halo {
                reflect: true
                spread: field.rim ? .6 : 3
                sigmaOut: field.rim?.sigma ?? 14
                sigmaIn: field.rim ? 24 : 18
                tone: field.hazeUrgent ? field.theme.urgent : field.theme.col(field.rim?.tone, field.theme.accent)
                strength: field.rim?.strength ?? .2
                outGain: field.rim ? .92 : .45
            }
        }
    }

    // ───────────────────────────── workspace switch: a front of fog with a side
    WsFront { id: wsFront; theme: field.theme }
    property int curWsId: -1          // plain value, set on start and by our own handler (a binding
                                     // could update before the event arrives → no direction)

    // ───────────────────────────── band content
    Item {
        id: band
        width: parent.width; height: field.bandH

        // the line: thin, dissolving at both ends — and around the words of a notice
        // (notice.gap > 0) it opens a soft gap, so nothing runs through the text
        Repeater {
            model: [-1, 1]
            Rectangle {
                id: half
                required property int modelData
                readonly property bool east: modelData > 0       // ("right" is an anchor line)
                readonly property real x0: 130
                readonly property real x1: field.lineEnd
                readonly property real cxl: band.width / 2
                readonly property real total: x1 - x0
                readonly property real len: east ? x1 - cxl : cxl - x0
                readonly property real g: Math.min(Math.max(notice.gap, field.pickGap, mode.gap), len - 1)
                readonly property real f: 40                      // fade length at the gap
                readonly property real a: 0.7
                readonly property real pEnd: 0.18 * total / len    // outer dissolve, as before
                readonly property real pIn: Math.max(pEnd, (len - g - f) / len)
                readonly property real pGap: Math.max(pIn, (len - g) / len)
                readonly property real aGap: g > 0 ? 0 : a
                // one more soft gap where words sit on this half — no line through words,
                // ever: the progress label (left), the count of hidden beads (right)
                readonly property real hf: 18
                readonly property real holeOp: east ? notice.moreShown : progressBar.opacity
                readonly property real hx0: east ? notice.moreX0 : progressBar.holeX0
                readonly property real hx1: east ? notice.moreX1 : progressBar.holeX1
                // position along the gradient, measured from the OUTER end inward
                function pos(px) { return Math.max(0, Math.min(1, east ? (x1 - px) / len : (px - x0) / len)) }
                readonly property var stops: {
                    const base = (p) => p <= 0 ? 0 : p < pEnd ? a * p / pEnd : p <= pIn ? a
                                      : p < pGap ? a + (aGap - a) * (p - pIn) / (pGap - pIn) : aGap;
                    const h = [hx0 - hf, hx0, hx1, hx1 + hf].map(pos).sort((u, v) => u - v);
                    const op = holeOp > 0.001 ? holeOp : 0;
                    const mul = (p) => p <= h[0] || p >= h[3] ? 1
                                     : p < h[1] ? 1 - op * (p - h[0]) / Math.max(1e-6, h[1] - h[0])
                                     : p <= h[2] ? 1 - op
                                     : 1 - op * (h[3] - p) / Math.max(1e-6, h[3] - h[2]);
                    return [0, pEnd, pIn, pGap, 1].concat(h).sort((u, v) => u - v)
                                                  .map(p => ({ p: p, a: base(p) * mul(p) }));
                }
                function c(i) { return field.rgba(field.theme.fgBright, stops[i].a) }
                x: east ? cxl : x0
                y: 15; width: len; height: 1
                // stops are written from the OUTER end inward, so mirror the right half
                transform: Scale { origin.x: half.width / 2; xScale: half.east ? -1 : 1 }
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: half.stops[0].p; color: half.c(0) }
                    GradientStop { position: half.stops[1].p; color: half.c(1) }
                    GradientStop { position: half.stops[2].p; color: half.c(2) }
                    GradientStop { position: half.stops[3].p; color: half.c(3) }
                    GradientStop { position: half.stops[4].p; color: half.c(4) }
                    GradientStop { position: half.stops[5].p; color: half.c(5) }
                    GradientStop { position: half.stops[6].p; color: half.c(6) }
                    GradientStop { position: half.stops[7].p; color: half.c(7) }
                    GradientStop { position: half.stops[8].p; color: half.c(8) }
                }
            }
        }

        // pillars: one per workspace; height = window count
        readonly property var wsById: {
            const m = {};
            for (const w of Hyprland.workspaces.values) if (w.id > 0) m[w.id] = w;
            return m;
        }
        readonly property int wsCount: Math.max(5, ...Object.keys(wsById).map(Number))
        // the fog condenses under each pillar as under each word on the right (Cond, as
        // dense as for text): on a light picture they would vanish otherwise. One soft
        // spot per pillar, as tall as it — neighbours run together and wrap the row
        // instead of boxing it. A row of its own beneath the pillars: the focused pillar
        // is a layer (its glow), which would clip a spot drawn inside it.
        Item {
            x: 22; y: 6; height: 18
            width: pillarRow.width
            Row {
                spacing: 9
                Repeater {
                    model: band.wsCount
                    Item {
                        id: q
                        required property int index
                        readonly property Item pillar: pillarRep.count > index ? pillarRep.itemAt(index) : null
                        width: 2; height: 18
                        Item {
                            // the stroke itself: a core as thin as the pillar, so the
                            // fog thins between pillars instead of filling the row
                            width: 2
                            height: q.pillar ? q.pillar.height : 3
                            y: 18 - height
                            // neighbours overlap and their fog adds up, and a bright
                            // picture asks for more than 1 (4.5:1 is out of reach there):
                            // capped, then lighter, so the row reads like the words on
                            // the right rather than a dark plate
                            Cond { id: spot; kind: "txt"; radius: 1; strength: Math.min(spot.local, 1) * 0.6 }
                        }
                    }
                }
            }
            Row {
                id: pillarRow
                height: 18; spacing: 9
                Repeater {
                    id: pillarRep
                    model: band.wsCount
                    Rectangle {
                        id: p
                        required property int index
                        readonly property var ws: band.wsById[index + 1] ?? null
                        readonly property int n: ws ? ws.toplevels.values.length : 0
                        readonly property bool on: Hyprland.focusedWorkspace?.id === index + 1
                        // urgent: smoulders (a slow pulse) once the light has landed on it
                        readonly property bool urg: ws && !on ? ws.urgent && field.urgeFlying !== index + 1 : false
                        property real ember: 1
                        SequentialAnimation on ember {
                            running: p.urg; loops: Animation.Infinite
                            NumberAnimation { to: 0.45; duration: 1200; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1.0; duration: 1200; easing.type: Easing.InOutSine }
                        }
                        width: 2
                        height: (n ? Math.min(17, 6 + 3 * n) : 3) + (on ? 3 : 0)
                        y: 18 - height
                        color: on ? field.theme.accent : urg ? field.theme.urgent : field.theme.fgBright
                        opacity: on ? 1 : urg ? ember : n ? 0.55 : 0.35
                        Behavior on height { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 500 } }
                        Behavior on opacity { enabled: !p.urg; NumberAnimation { duration: 500 } }
                        layer.enabled: on
                        layer.effect: MultiEffect {
                            shadowEnabled: true; shadowColor: field.theme.accent
                            shadowBlur: 0.6; shadowOpacity: 0.8; blurMax: 16
                            shadowHorizontalOffset: 0; shadowVerticalOffset: 0
                        }
                        // click → go there. The stroke is 2px: the hit area is the pillar's
                        // whole slot (row step) over the full band height.
                        MouseArea {
                            x: -4; width: 11
                            y: -(6 + p.y); height: field.bandH
                            cursorShape: p.on ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: if (!p.on) Quickshell.execDetached(["hyprctl", "dispatch",
                                `hl.dsp.focus({ workspace = "${p.index + 1}" })`])
                        }
                    }
                }
            }
        }

        Progress { id: progressBar; theme: field.theme; lineY: 15.5 }

        // a submap holding the keys (session mode): its keys at the line's centre
        Mode { id: mode; theme: field.theme }

        UrgeLight {
            id: urge
            theme: field.theme
            lineY: 15.5
            onLanded: field.urgeFlying = -1
        }

        SystemClock { id: clock; precision: SystemClock.Minutes }
        Row {
            id: rightRow
            anchors.right: parent.right; anchors.rightMargin: 22
            height: parent.height; spacing: 16
            // do not disturb: notices go straight to beads while this word is here;
            // click: they are told again
            Text {
                id: quietWord
                visible: opacity > 0
                opacity: field.quiet ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                anchors.verticalCenter: parent.verticalCenter
                text: "Quiet"
                color: quietCond.lifted || quietArea.containsMouse ? field.theme.fgWhite : field.theme.fgDim
                Behavior on color { ColorAnimation { duration: 300 } }
                font: field.theme.labelFont
                Cond { id: quietCond; kind: "dim" }
                MouseArea {
                    id: quietArea
                    anchors.fill: parent; anchors.margins: -5
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: field.quietOff()
                }
            }
            Tray { id: trayItem; theme: field.theme; fogMenu: fogMenu }
            Status { id: statusItem; theme: field.theme; fogMenu: fogMenu; levels: field.levels }
            // the keyboard layout, only where there is more than one; click: the next
            Text {
                id: layoutWord
                visible: field.layouts.length > 1
                anchors.verticalCenter: parent.verticalCenter
                text: (field.layouts[field.layoutIndex] ?? "").toUpperCase()
                color: layoutCond.lifted ? field.theme.fgWhite : field.theme.fgDim
                Behavior on color { ColorAnimation { duration: 700 } }
                font: field.theme.labelFont
                Cond { id: layoutCond; kind: "dim" }
                MouseArea {
                    anchors.fill: parent; anchors.margins: -5
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["hyprctl", "switchxkblayout", "current", "next"])
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.date, "dd.MM")
                color: dateCond.lifted ? field.theme.fgWhite : field.theme.fgDim
                Behavior on color { ColorAnimation { duration: 700 } }
                font: field.theme.dateFont
                Cond { id: dateCond; kind: "dim" }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.date, "HH:mm")
                color: field.theme.fgWhite
                font: field.theme.clockFont
                Cond { kind: "txt" }
            }
        }
    }

    // ───────────────────────────── notifications: told by light on the line
    Notice {
        id: notice
        theme: field.theme
        lineX0: 130
        lineX1: field.lineEnd
        lineY: 15.5
        bandH: field.bandH
        host: field
    }

    // ───────────────────────────── Hyprland: focused window geometry
    property bool again: false
    // A query asked before the scene changed (workspace switch, window closed) must not
    // light mist on what has already left: every such event opens a new epoch and
    // answers from an older one are thrown away.
    property int epoch: 0
    property int askedEpoch: 0
    function poke() { if (aw.running) again = true; else { askedEpoch = epoch; aw.running = true } }
    // When did the compositor last start moving things? (event timestamps)
    property real openAt: 0
    property real moveAt: 0
    property real wsAt: 0
    property string lastAddr: ""
    property int lastWs: -1
    property string lastGeom: ""
    property var gone: ({})          // closed addresses hyprctl may still report as active

    function takeActive(txt) {
        if (askedEpoch !== epoch) { again = true; return }      // stale: re-ask on exit
        let j = null;
        try { j = JSON.parse(txt) } catch (e) {}
        const now = Date.now();
        const left = (at, ms) => Math.max(0, at + ms - now);
        // second guard: an answer about a window that is not on the focused workspace
        // (as Quickshell's own event stream knows it) is stale too
        // (only right after a switch, so a lagging model can never loop the queries)
        const focusedWs = Hyprland.focusedWorkspace?.id;
        if (Date.now() - wsAt < 1000 && j?.workspace?.id !== undefined && focusedWs !== undefined
                && j.workspace.id !== focusedWs) {
            again = true; return;
        }
        const wsNow = j?.workspace?.id ?? focusedWs ?? -1;
        const wsChanged = wsNow !== lastWs;
        lastWs = wsNow;
        for (const a in gone) if (now - gone[a] > 1500) delete gone[a];
        if (!j || !j.at || j.fullscreen > 0 || (mon && j.monitor !== mon.id) || gone[j.address]) {
            lastAddr = ""; lastGeom = "";
            setFocus(null, 0, wsChanged ? 120 : 700);
            return;
        }
        const ox = mon ? mon.x : 0, oy = mon ? mon.y : 0;
        const r = { x: j.at[0] - ox, y: j.at[1] - oy, w: j.size[0], h: j.size[1] };
        const g = [r.x, r.y, r.w, r.h].join(",");
        let settle = 0, fade = 700;                       // plain focus change: crossfade in place
        if (wsChanged) {                                  // the workspace slid in
            settle = left(wsAt, msWs) + 60; fade = 120;
        } else if (j.address !== lastAddr && now - openAt < msIn + 400) {   // a new window flies in
            settle = left(openAt, msIn) + 60; fade = 200;
        } else if (j.address === lastAddr && g !== lastGeom) {            // the same window re-tiled
            settle = Math.max(left(moveAt, msMove), left(openAt, msIn)) + 60; fade = 150;
        } else if (now - moveAt < msMove + 400) {          // focus fell to a neighbour that is growing
            settle = left(moveAt, msMove) + 60; fade = 200;
        }
        lastAddr = j.address; lastGeom = g;
        setFocus(r, settle, fade);
        // arrived at a window that called: its mist holds the urgent colour for 2.2s
        if (calling[j.address]) { delete calling[j.address]; urgeOn.interval = Math.max(1, settle); urgeOn.restart() }
    }

    // ───────────────────────────── urgency on another workspace (§5)
    property var calling: ({})           // addresses that called from elsewhere
    property int urgeFlying: -1          // the pillar the light is still running to
    property bool hazeUrgent: false
    Timer { id: urgeOn; onTriggered: { field.hazeUrgent = true; urgeOff.restart() } }
    Timer { id: urgeOff; interval: 700 + 2200; onTriggered: field.hazeUrgent = false }
    function urgeFrom(addr, txt) {
        let cs; try { cs = JSON.parse(txt) } catch (e) { return }
        const c = cs.find(x => x.address === addr);
        if (!c || !c.workspace || c.workspace.id <= 0) return;
        const ws = c.workspace.id;
        if (ws === Hyprland.focusedWorkspace?.id) return;           // here: no run
        if (mon && c.monitor !== mon.id) return;                   // another screen's band
        calling[addr] = Date.now();
        const w = band.wsById[ws];
        const n = w ? w.toplevels.values.length : 0;
        const h = n ? Math.min(17, 6 + 3 * n) : 3;
        urgeFlying = ws;
        urge.run(field.lineEnd, 130, 22 + (ws - 1) * 11 + 1, 6 + 18 - h);
    }
    Process {
        id: urgeProbe
        property string addr: ""
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector { onStreamFinished: field.urgeFrom(urgeProbe.addr, text) }
    }
    Process {
        id: aw
        command: ["hyprctl", "-j", "activewindow"]
        stdout: StdioCollector { onStreamFinished: field.takeActive(text) }
        // restart on the next tick, after this run's output has been delivered
        onExited: if (field.again) Qt.callLater(() => { field.again = false; field.poke() })
    }
    readonly property var watched: ["activewindowv2", "openwindow", "closewindow", "movewindowv2",
        "changefloatingmode", "fullscreen", "workspacev2", "focusedmonv2", "moveworkspacev2"]
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name === "urgent") {
                if (!urgeProbe.running) { urgeProbe.addr = "0x" + ev.data; urgeProbe.running = true }
                return;
            }
            if (!field.watched.includes(ev.name)) return;
            const now = Date.now();
            if (ev.name === "closewindow") field.gone["0x" + ev.data] = now;
            // Hyprland reuses window addresses: a new window may get the address of one
            // just closed — it is alive again, forget it was gone
            if (ev.name === "openwindow") delete field.gone["0x" + ev.data.split(",")[0]];
            if (ev.name === "workspacev2" || ev.name === "focusedmonv2") {
                // the old workspace is already sliding away: its mist goes with it, now
                field.epoch++; field.wsAt = now; field.drop(0); field.curKey = "";  // instant: the leaving window uncovers it
                if (ev.name === "workspacev2") {
                    const to = parseInt(ev.data.split(",")[0]);
                    wsFront.go(field.curWsId, to);
                    field.curWsId = to;
                }
            } else if ((ev.name === "closewindow" && "0x" + ev.data === field.lastAddr)
                       || (ev.name === "activewindowv2" && (ev.data === "" || ev.data === ","))) {
                // the misted window is leaving / focus went to nothing: right away, no
                // round trip (hyprctl still reports a closing window as active)
                field.epoch++; field.moveAt = now; field.drop(200); field.curKey = ""; field.lastAddr = "";
            } else if (ev.name === "openwindow") field.openAt = now;
            else if (ev.name !== "activewindowv2") field.moveAt = now;
            field.poke();
        }
    }
    // keyboard resizes and layout messages emit no event — a slow safety net
    Timer { interval: 1200; running: true; repeat: true; onTriggered: field.poke() }

    // the keyboard layout: the main keyboard's layout list and the active one
    property var layouts: []
    property int layoutIndex: 0
    Process {
        id: layoutProbe
        running: true
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d; try { d = JSON.parse(text) } catch (e) { return }
                const kb = (d.keyboards || []).find(k => k.main) ?? (d.keyboards || [])[0];
                if (!kb) return;
                field.layouts = String(kb.layout || "").split(",").map(x => x.trim()).filter(x => x);
                field.layoutIndex = kb.active_layout_index ?? 0;
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(ev) { if (ev.name === "activelayout" || ev.name === "configreloaded") layoutProbe.running = true }
    }

    // one-shot probes: live gaps/rounding, wallpaper luminance
    Process {
        running: true
        command: ["sh", "-c", "for o in general:gaps_in general:gaps_out decoration:rounding; do hyprctl -j getoption $o; echo; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const chunk of text.split(/\n(?=\{)/)) {
                    let o; try { o = JSON.parse(chunk) } catch (e) { continue }
                    const v = o.int ?? parseInt(String(o.css ?? "").trim().split(/\s+/)[0]);
                    if (isNaN(v)) continue;
                    if (o.option === "general:gaps_in") field.gapIn = v;
                    else if (o.option === "general:gaps_out") field.gapOut = v;
                    else if (o.option === "decoration:rounding") field.rounding = v;
                }
            }
        }
    }
    Process {
        id: lumProbe
        command: ["magick", field.wallShown + "[0]", "-resize", "96x54!", "-colorspace", "RGB",
                  "-fx", "0.2126*r+0.7152*g+0.0722*b", "-format", "%[fx:mean]", "info:"]
        stdout: StdioCollector { onStreamFinished: { const v = parseFloat(text); if (!isNaN(v)) field.lum = v } }
    }
    Component.onCompleted: { curWsId = Hyprland.focusedWorkspace?.id ?? -1; poke() }
}
