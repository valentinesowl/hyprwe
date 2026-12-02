// Progress.qml — long work lives on the line itself (LANGUAGE.md §5 «Прогресс»).
// A stretch of the line fills with light, led by a head dot; the label stays in the fog
// ("UPDATE 42%": dim, tracked). On completion the head flares and goes out, the label
// surfaces ("updated · 14 packages": text colour, tight) — then everything dissolves.
// Fed over IPC by `hwe update`: progress <label> <pct> …, progressdone <text>.
// Updates stop for 60s → it dissolves on its own (a stale job leaves no trace).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

Item {
    id: pg
    required property var theme
    required property real lineY
    x: 150; height: 30
    width: seg.width + 14 + label.implicitWidth
    opacity: on ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }

    property bool on: false
    property bool done: false
    property string title: ""
    property real frac: 0

    function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    // where the line must open a gap so it never runs through the label (absolute x)
    readonly property real holeX0: x + label.x - 12
    readonly property real holeX1: x + label.x + label.width + 12

    function set(t, pct) {
        if (!on || done) { done = false; head.scale = 1; head.opacity = 1 }
        title = t; frac = Math.max(0, Math.min(1, pct / 100)); on = true;
        label.text = t.toUpperCase() + "  " + Math.round(frac * 100) + "%";
        stale.restart(); away.stop();
    }
    function finish(text) {
        if (!on) return;
        frac = 1; done = true; label.text = text;
        flare.restart(); stale.stop(); away.restart();
    }
    Timer { id: stale; interval: 60000; onTriggered: pg.on = false }
    Timer { id: away; interval: 900 + 2600; onTriggered: pg.on = false }

    property real fillW: frac * seg.width
    Behavior on fillW { NumberAnimation { duration: 500 } }

    Item {
        id: seg
        width: 360; height: 2
        y: pg.lineY - 1
        Rectangle {                       // the lit stretch, fading in from its start
            width: pg.fillW; height: 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: pg.rgba(pg.theme.accent, 0) }
                GradientStop { position: 1.0; color: pg.rgba(pg.theme.accent, 0.85) }
            }
        }
        Item {                            // the head
            id: head
            x: pg.fillW; y: 1
            Rectangle {
                x: -8; y: -8; width: 16; height: 16; radius: 8
                color: pg.rgba(pg.theme.accent, 0.5)
                layer.enabled: true
                layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 12 }
            }
            Rectangle {
                x: -3.5; y: -3.5; width: 7; height: 7; radius: 3.5
                color: Qt.tint(pg.theme.accent, Qt.rgba(1, 1, 1, 0.4))
            }
        }
    }
    SequentialAnimation {                 // done: the head flares and goes out
        id: flare
        PauseAnimation { duration: 450 }  // let the fill reach the end
        NumberAnimation { target: head; property: "scale"; to: 2.4; duration: 360; easing.type: Easing.OutCubic }
        ParallelAnimation {
            NumberAnimation { target: head; property: "scale"; to: 0; duration: 540; easing.type: Easing.InCubic }
            NumberAnimation { target: head; property: "opacity"; to: 0; duration: 540 }
        }
    }

    Text {
        id: label
        x: seg.width + 14
        anchors.verticalCenter: parent.verticalCenter
        color: pg.done || lc.lifted ? pg.theme.fgWhite : pg.theme.fgDim
        font.family: pg.theme.family
        font.pixelSize: pg.done ? 11 : 9.5
        font.letterSpacing: pg.done ? 0.3 : 2.5
        Behavior on color { ColorAnimation { duration: 600 } }
        Behavior on font.letterSpacing { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
        Cond { id: lc; kind: pg.done ? "txt" : "dim" }
    }
}
