// WsFront.qml — a workspace switch has a side (LANGUAGE.md §5 «Рабочие пространства»).
// One gesture with the compositor: Hyprland's workspace animation is `slidefade 12%`
// on the curve "fog" (0.45,0,0.2,1), 800ms (templates/hypr/theme.lua.j2). The
// front of fog runs the SAME 800ms on the SAME curve, so it crosses the screen while
// the old windows dissolve and before the new ones surface. A light jumps from the
// old pillar to the new one, the same way.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

Item {
    id: f
    required property var theme
    anchors.fill: parent

    // pillars: Row at x 22, spacing 9, width 2 → centre of pillar n (1-based)
    function pillarX(id) { return 22 + (id - 1) * 11 + 1 }

    function go(fromId, toId) {
        if (!(fromId > 0) || !(toId > 0) || fromId === toId) return;
        const dir = toId > fromId ? 1 : -1;
        sweep.stop(); jump.stop();
        // starts at the screen edge (half of it already in view), so it moves with the
        // dissolving windows from the first frame instead of arriving after them
        // ...and ends fully past the far edge (radius 380): hiding it while still on
        // screen snapped a strip off at the edge — read as a window flickering
        front.fromX = dir > 0 ? -150 : f.width + 150;
        front.toX = dir > 0 ? f.width + 400 : -400;
        dot.fromX = pillarX(fromId); dot.toX = pillarX(toId);
        sweep.restart(); jump.restart();
    }

    // ───────────────────────── the front: a tall soft column of fog (cloud.frag)
    ShaderEffect {
        id: front
        property real fromX: 0
        property real toX: 0
        property real cxp: -1000
        visible: sweep.running
        anchors.fill: parent
        property vector2d sizev: Qt.vector2d(width, height)
        property vector2d centerv: Qt.vector2d(cxp, height / 2)
        property vector2d radiiv: Qt.vector2d(380, height * 1.4)
        property color tone: f.theme.bgDark
        property real plateau: 0.2
        property real strength: 0.55
        fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
    }
    NumberAnimation {
        id: sweep
        target: front; property: "cxp"
        from: front.fromX; to: front.toX
        duration: 800
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.45, 0, 0.2, 1, 1, 1]       // = Hyprland curve "fog"
    }

    // ───────────────────────── the light jumping pillar → pillar
    Item {
        id: dot
        property real fromX: 0
        property real toX: 0
        x: fromX; y: 15
        opacity: 0
        Rectangle {
            x: -8; y: -8; width: 16; height: 16; radius: 8
            color: Qt.rgba(f.theme.accent.r, f.theme.accent.g, f.theme.accent.b, 0.5)
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 14 }
        }
        Rectangle {
            x: -2; y: -2; width: 4; height: 4; radius: 2
            color: Qt.rgba(0.6 + 0.4 * f.theme.accent.r, 0.6 + 0.4 * f.theme.accent.g, 0.6 + 0.4 * f.theme.accent.b, 1)
        }
    }
    SequentialAnimation {
        id: jump
        ScriptAction { script: { dot.x = dot.fromX; dot.opacity = 1 } }
        NumberAnimation { target: dot; property: "x"; to: dot.toX; duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.45, 0, 0.2, 1, 1, 1] }
        NumberAnimation { target: dot; property: "opacity"; to: 0; duration: 300 }
    }
}
