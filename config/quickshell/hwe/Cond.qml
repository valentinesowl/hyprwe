// Cond.qml — the fog condensing under ONE word (LANGUAGE.md §6 «Сгущение под словом»).
// Put it inside the word (a Text): z −1 draws it beneath the word's own glyphs, and it
// follows the word's opacity. No edge: mist.frag, a flat core under the word with a
// gaussian falloff (~22px sideways, ~10px up/down). Its strength is exactly what the
// picture under the word still lacks for 4.5:1 after the fog its surface already lays
// (Density.need). A dim word that would need ≥0.70 steps into the text colour instead
// (`lifted` — the word switches its colour and keeps its rank by tracking).
import QtQuick

ShaderEffect {
    id: c
    property string kind: "dim"          // "txt" (fg_white) | "dim" (fg_dim)
    property string surface: "band"      // "band" | "note" | "edge": fog already there
    property real offsetX: 0             // the window's position on screen (Edge)
    property real offsetY: 0
    property bool lifted: false
    property real aim: 0
    property real local: aim
    Behavior on local { NumberAnimation { duration: 900; easing.type: Easing.InOutCubic } }

    function measure() {
        const t = c.parent;
        if (!t || t.width < 1 || !t.visible) return;
        const p = t.mapToItem(null, 0, 0);
        const x0 = p.x + offsetX, y0 = p.y + offsetY, x1 = x0 + t.width, y1 = y0 + t.height;
        let r = Density.need(kind, surface, x0, y0, x1, y1), lift = false;
        if (kind === "dim" && r.local >= 0.70) {
            const w = Density.need("txt", surface, x0, y0, x1, y1);
            if (w.local < r.local) { lift = true; r = w }
        }
        lifted = lift; aim = r.local;
    }
    // positions change through layouts several levels up: re-measure gently
    Timer { interval: 600; running: true; repeat: true; triggeredOnStart: true; onTriggered: c.measure() }
    Connections { target: Density; function onMapChanged() { c.measure() } }

    z: -1
    readonly property real padX: 26
    readonly property real padY: 12
    x: -padX; y: -padY
    width: parent ? parent.width + 2 * padX : 0
    height: parent ? parent.height + 2 * padY : 0
    visible: local > 0.004
    property vector4d rectv: Qt.vector4d(padX, padY, parent ? parent.width : 0, parent ? parent.height : 0)
    property vector2d sizev: Qt.vector2d(width, height)
    property color tone: Density.theme ? Density.theme.bgDark : "black"
    property real radius: parent ? Math.min(parent.height / 2, 6) : 0
    property real spread: 0
    property real sigmaOut: 9
    property real sigmaIn: 100000
    property real strength: local
    property real fadeTop: 0
    property real outGain: 1
    property real aspect: 2
    fragmentShader: Qt.resolvedUrl("mist.frag.qsb")
}
