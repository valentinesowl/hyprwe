// Edge.qml — the right edge: the surface of levels (LANGUAGE.md §5 «Правая кромка»).
// Sound / light / microphone as long vertical threads that go into the haze above and
// below; the lit part is the level, the one just changed is lit in accent. The edge fog
// (up to 60%) has no edge of its own: an elliptical cloud fading to nothing at the top,
// the bottom and inward. Opens ONLY on an explicit act (Levels.touched: keys, click or
// scroll on an icon), melts after 1.7s. Once open, the pointer may rest on it — it
// stays while the pointer is there; scroll on a thread or click on it sets that level.
// Input exists only while it is open and only over the threads.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: edge
    required property var modelData
    required property var theme
    required property var levels
    screen: modelData

    anchors { top: true; bottom: true; right: true }
    exclusionMode: ExclusionMode.Normal      // below the band's reserved zone
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hwe-levels"
    implicitWidth: 260
    color: "transparent"

    property bool on: false
    property string hot: ""
    readonly property Region noInput: Region {}
    readonly property Region threadsInput: Region { item: threads }
    mask: on ? threadsInput : noInput

    function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    function show(kind, hold) {
        if (!on) Density.refreshWins();          // what lies under the words now (§6)
        hot = kind;
        on = true;
        melt.interval = hold || 1700;
        if (!pointer.hovered) melt.restart();
    }
    Connections {
        target: edge.levels
        function onTouched(kind) { edge.show(kind) }
    }
    Timer { id: melt; onTriggered: edge.on = false }

    // the edge fog
    ShaderEffect {
        anchors.fill: parent
        opacity: edge.on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: edge.on ? 450 : 900; easing.type: Easing.InOutQuad } }
        property vector2d sizev: Qt.vector2d(width, height)
        property vector2d centerv: Qt.vector2d(width, height / 2)
        property vector2d radiiv: Qt.vector2d(width, height / 2)
        property color tone: edge.theme.bgDark
        property real plateau: 0.3
        property real strength: 0.6
        fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
    }

    Row {
        id: threads
        anchors.right: parent.right; anchors.rightMargin: 44 - 26     // last thread 44px from the edge
        y: 110; height: parent.height - 220
        spacing: 62 - 50               // the slots are 50px wide (hit area), threads 62px apart
        opacity: edge.on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: edge.on ? 600 : 900; easing.type: Easing.OutCubic } }
        transform: Translate {
            x: edge.on ? 0 : 14
            Behavior on x { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
        }
        HoverHandler {
            id: pointer
            onHoveredChanged: if (hovered) melt.stop(); else if (edge.on) { melt.interval = 600; melt.restart() }
        }

        Repeater {
            model: ["vol", "light", "mic"]
            Item {
                id: slot
                required property string modelData
                readonly property bool present: edge.levels.has(modelData)
                readonly property bool isHot: edge.hot === modelData
                readonly property bool mute: edge.levels.isMuted(modelData)
                readonly property real v: present ? edge.levels.value(modelData) : 0
                // the band the level may occupy: 6% … 94% of the thread
                readonly property real lo: height * 0.94
                readonly property real span: height * 0.88
                visible: present
                width: 50; height: threads.height

                Rectangle {                  // the thread itself, dissolving at both ends
                    x: 24.5; width: 1; height: parent.height
                    gradient: Gradient {
                        GradientStop { position: 0.0;  color: edge.rgba(edge.theme.fgDim, 0) }
                        GradientStop { position: 0.12; color: edge.rgba(edge.theme.fgDim, 0.7) }
                        GradientStop { position: 0.88; color: edge.rgba(edge.theme.fgDim, 0.7) }
                        GradientStop { position: 1.0;  color: edge.rgba(edge.theme.fgDim, 0) }
                    }
                }
                Rectangle {                  // the lit part
                    id: fill
                    property real h: slot.v * slot.span
                    Behavior on h { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                    x: 24; width: 2
                    y: slot.lo - h; height: h
                    color: slot.isHot ? edge.theme.accent : edge.theme.fgBright
                    opacity: slot.mute ? 0.25 : slot.isHot ? 1 : 0.7
                    Behavior on color { ColorAnimation { duration: 300 } }
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                    layer.enabled: slot.isHot && !slot.mute
                    layer.effect: MultiEffect {
                        shadowEnabled: true; shadowColor: edge.theme.accent
                        shadowBlur: 0.6; shadowOpacity: 0.8; blurMax: 16
                        shadowHorizontalOffset: 0; shadowVerticalOffset: 0
                    }
                }
                Text {                       // the value, beside the top of the light
                    anchors.right: parent.right; anchors.rightMargin: 50 - 24 + 12
                    y: slot.lo - fill.h - height / 2
                    text: slot.mute ? "mute" : Math.round(slot.v * 100)
                    color: slot.isHot || vc.lifted ? edge.theme.fgWhite : edge.theme.fgDim
                    font.family: edge.theme.family; font.pixelSize: 11
                    Cond { id: vc; kind: slot.isHot ? "txt" : "dim"; surface: "edge"
                           offsetX: Density.w - edge.width; offsetY: Density.h - edge.height }
                }
                Text {                       // the name, above the thread
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -26
                    text: slot.modelData.toUpperCase()
                    color: nc.lifted ? edge.theme.fgWhite : edge.theme.fgDim
                    font.family: edge.theme.family; font.pixelSize: 9; font.letterSpacing: 2.5
                    Cond { id: nc; kind: "dim"; surface: "edge"
                           offsetX: Density.w - edge.width; offsetY: Density.h - edge.height }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (m) => edge.levels.set(slot.modelData, (slot.lo - m.y) / slot.span)
                    onWheel: (w) => edge.levels.step(slot.modelData, w.angleDelta.y > 0 ? 0.05 : -0.05)
                }
            }
        }
    }
}
