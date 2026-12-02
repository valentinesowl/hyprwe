// UrgeLight.qml — urgency on another workspace (LANGUAGE.md §5 «Срочность на другом
// пространстве»): an `urgent` light runs left along the band line and jumps down onto
// the pillar of the workspace that called; the pillar then smoulders (Field).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

Item {
    id: u
    required property var theme
    required property real lineY
    signal landed()

    function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    property real fromX: 0
    property real lineStart: 0
    property real px: 0          // pillar centre x
    property real py: 0          // pillar top y
    function run(from, start, pillarX, pillarTop) {
        fromX = from; lineStart = start; px = pillarX; py = pillarTop;
        go.restart();
    }

    Item {
        id: light
        x: u.fromX; y: u.lineY
        opacity: 0
        Rectangle {                       // trail behind the dot (it runs left: trail to the right)
            id: trail
            x: 0; y: -0.5; height: 1; width: 0
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: u.rgba(u.theme.urgent, 0.9) }
                GradientStop { position: 1.0; color: u.rgba(u.theme.urgent, 0.0) }
            }
        }
        Rectangle {                       // glow
            x: -9; y: -9; width: 18; height: 18; radius: 9
            color: u.rgba(u.theme.urgent, 0.45)
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 16 }
        }
        Rectangle {                       // core
            x: -2.5; y: -2.5; width: 5; height: 5; radius: 2.5
            color: Qt.tint(u.theme.urgent, Qt.rgba(1, 1, 1, 0.4))
        }
    }

    SequentialAnimation {
        id: go
        ScriptAction { script: { light.x = u.fromX; light.y = u.lineY; trail.width = 0; light.opacity = 1 } }
        ParallelAnimation {               // along the line, to its left end
            NumberAnimation { target: light; property: "x"; to: u.lineStart; duration: 1100; easing.type: Easing.InOutCubic }
            SequentialAnimation {
                NumberAnimation { target: trail; property: "width"; to: 200; duration: 550; easing.type: Easing.OutCubic }
                NumberAnimation { target: trail; property: "width"; to: 0; duration: 550; easing.type: Easing.InCubic }
            }
        }
        ParallelAnimation {               // the jump down onto the pillar
            NumberAnimation { target: light; property: "x"; to: u.px; duration: 420; easing.type: Easing.InOutQuad }
            NumberAnimation { target: light; property: "y"; to: u.py; duration: 420; easing.type: Easing.InOutQuad }
        }
        ScriptAction { script: u.landed() }
        NumberAnimation { target: light; property: "opacity"; to: 0; duration: 500; easing.type: Easing.OutCubic }
    }
}
