// BeadPeek.qml — the gist of a missed notice, while a bead is pointed at (LANGUAGE.md §5).
// A small cloud below the band, under the bead: APP · how long ago / title / body.
// It only shows — never takes input (empty mask), opens nothing; acts stay clicks.
// Mechanics: a popup of the field (popups of the Bottom-layer field render above
// windows), fixed size and anchored once per appearance; moving between beads only
// slides the cloud inside it (a popup is never resized or re-anchored while shown).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

PopupWindow {
    id: pk
    required property var notice
    required property var theme
    required property var host
    required property int bandH

    readonly property real surfW: 680
    readonly property real surfH: 140
    readonly property real pad: 60
    property real anchorRight: 0
    property var it: null
    property real bx: 0                  // the bead's centre, in this surface
    property bool want: false

    Connections {
        target: pk.notice
        function onHoverKeyChanged() { pk.follow() }
    }
    function follow() {
        const k = notice.hoverKey;
        if (k < 0) { hideT.restart(); return }          // a grace: moving between beads doesn't blink
        const x = notice.info(k);
        if (!x) return;
        hideT.stop();
        if (!visible) anchorRight = Math.min(notice.host.width - 8, notice.lineX1 + 240);
        it = x;
        bx = notice.hoverX - (anchorRight - surfW);
        want = true;
    }
    Timer { id: hideT; interval: 140; onTriggered: pk.want = false }

    visible: want || body.opacity > 0.01
    color: "transparent"
    mask: Region {}                      // never takes input
    anchor.window: host
    anchor.rect.x: anchorRight
    anchor.rect.y: bandH - 4
    anchor.rect.width: 1
    anchor.rect.height: 1
    anchor.edges: Edges.Bottom | Edges.Left
    anchor.gravity: Edges.Bottom | Edges.Left
    anchor.adjustment: PopupAdjustment.Slide
    implicitWidth: surfW
    implicitHeight: surfH

    Item {
        id: body
        anchors.fill: parent
        opacity: pk.want ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        // the cloud's centre follows the bead, kept inside the surface
        readonly property real cx: Math.max(col.width / 2 + pk.pad * 0.6,
                                   Math.min(pk.surfW - col.width / 2 - 24, pk.bx))
        property real sx: cx
        Behavior on sx { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        ShaderEffect {                   // the haze (cloud.frag: elliptical, no edge)
            anchors.fill: parent
            property vector2d sizev: Qt.vector2d(width, height)
            property vector2d centerv: Qt.vector2d(body.sx, col.y + col.height / 2)
            property vector2d radiiv: Qt.vector2d(col.width / 2 + pk.pad, col.height / 2 + pk.pad * 0.55)
            property color tone: pk.theme.bgDark
            property real plateau: 0.45
            property real strength: 0.85
            fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
        }

        ColumnLayout {
            id: col
            x: body.sx - width / 2
            y: 18
            spacing: 3
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: pk.it ? (pk.it.app || "").toUpperCase() + "   " + pk.notice.ago(pk.it.at) : ""
                color: pk.theme.fgDim
                font.family: pk.theme.family; font.pixelSize: 9; font.letterSpacing: 1.8
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: 400
                text: pk.it ? pk.it.title || "" : ""
                elide: Text.ElideRight
                color: pk.theme.fgWhite
                font.family: pk.theme.family; font.pixelSize: 12; font.weight: Font.Medium
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: 400
                visible: text !== ""
                text: pk.it ? pk.it.body || "" : ""
                elide: Text.ElideRight
                color: pk.theme.fgDim
                font.family: pk.theme.family; font.pixelSize: 11
            }
        }
    }
}
