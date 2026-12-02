// BeadList.qml — every missed notice, newest first (LANGUAGE.md §5), opened by the "+N"
// at the line's end. The same material as FogMenu: words surfacing from a haze under the
// band, right-aligned to the beads. Each entry: APP · how long ago / title  body.
// Left click: told again now (the list closes); right click: dismissed (it stays open).
// "clear all" at the end dismisses them all.
// Mechanics as FogMenu: a grabbing popup of the field, FIXED size, input only on the
// list, the wheel through a NoButton MouseArea; Esc or a click elsewhere closes.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

PopupWindow {
    id: bl
    required property var notice
    required property var theme
    required property var host
    required property int bandH

    property bool open: false
    property real anchorRight: 0         // x (in host) the words align to on the right
    readonly property real pad: 70
    readonly property real maxListW: 440
    readonly property real maxListH: 440
    readonly property real listH: Math.min(list.implicitHeight, maxListH)

    function toggle(rightX) {
        if (open) { open = false; return }
        anchorRight = rightX;
        open = true;
    }
    readonly property bool any: notice.keysNewest.length > 0
    onAnyChanged: if (!any) open = false
    // the compositor dismissed it (a click elsewhere)
    onVisibleChanged: if (!visible) open = false

    visible: open && any
    grabFocus: true
    mask: Region { item: flick }
    color: "transparent"
    anchor.window: host
    anchor.rect.x: anchorRight + pad
    anchor.rect.y: bandH
    anchor.rect.width: 1
    anchor.rect.height: 1
    anchor.edges: Edges.Bottom | Edges.Left
    anchor.gravity: Edges.Bottom | Edges.Left
    anchor.adjustment: PopupAdjustment.Slide
    implicitWidth: maxListW + 2 * pad
    implicitHeight: maxListH + pad + 20

    Item {
        id: body
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: bl.open = false
        opacity: 0
        Connections {
            target: bl
            function onVisibleChanged() { if (bl.visible) { body.opacity = 0; rise.restart() } }
        }
        NumberAnimation { id: rise; target: body; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }

        MouseArea {                      // the wheel (Flickable never sees it here)
            anchors.fill: parent
            z: 10
            acceptedButtons: Qt.NoButton
            onWheel: (e) => {
                const dy = e.pixelDelta.y !== 0 ? e.pixelDelta.y : e.angleDelta.y / 120 * 44;
                flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY - dy));
            }
        }

        ShaderEffect {                   // the haze behind the words
            anchors.fill: parent
            property vector2d sizev: Qt.vector2d(width, height)
            property vector2d centerv: Qt.vector2d(width - bl.pad - list.width / 2, 12 + bl.listH / 2)
            property vector2d radiiv: Qt.vector2d(list.width / 2 + bl.pad, bl.listH / 2 + bl.pad * 0.6)
            property color tone: bl.theme.bgDark
            // a tall, wide list over busy windows: a wider dense core than FogMenu's
            property real plateau: 0.72
            property real strength: 0.93
            fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
        }

        Flickable {
            id: flick
            anchors.right: parent.right
            anchors.rightMargin: bl.pad
            y: 12
            width: list.implicitWidth
            height: bl.listH
            contentWidth: width
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            ColumnLayout {
                id: list
                width: Math.min(bl.maxListW, implicitWidth)
                spacing: 4

                Repeater {
                    model: bl.notice.keysNewest
                    Item {
                        id: row
                        required property int modelData
                        readonly property var it: bl.notice.info(modelData)
                        Layout.alignment: Qt.AlignRight
                        implicitWidth: Math.min(bl.maxListW, Math.max(head.implicitWidth, line.implicitWidth)) + 12
                        implicitHeight: 36
                        // fade near the viewport edge, only where the list continues
                        readonly property real vy: { flick.contentY; list.implicitHeight; return row.mapToItem(flick, 0, 0).y }
                        opacity: Math.min(
                            flick.atYBeginning ? 1 : Math.max(0, Math.min(1, vy / 28)),
                            flick.atYEnd ? 1 : Math.max(0, Math.min(1, (flick.height - vy - height) / 28)))
                        Text {
                            id: head
                            anchors.right: parent.right; y: 2
                            text: row.it ? (row.it.app || "").toUpperCase() + "   " + bl.notice.ago(row.it.at) : ""
                            color: hover.hovered ? bl.theme.fgWhite : bl.theme.fgDim
                            Behavior on color { ColorAnimation { duration: 160 } }
                            font.family: bl.theme.family; font.pixelSize: 9; font.letterSpacing: 1.8
                        }
                        Row {
                            id: line
                            anchors.right: parent.right; y: 16
                            spacing: 10
                            Text {
                                text: row.it ? row.it.title || "" : ""
                                width: Math.min(implicitWidth, 220); elide: Text.ElideRight
                                color: row.it && row.it.level === "critical" && !hover.hovered
                                       ? Qt.tint(bl.theme.fgWhite, Qt.rgba(bl.theme.urgent.r, bl.theme.urgent.g, bl.theme.urgent.b, 0.35))
                                       : bl.theme.fgWhite
                                font.family: bl.theme.family; font.pixelSize: 12; font.weight: Font.Medium
                            }
                            Text {
                                visible: text !== ""
                                text: row.it ? row.it.body || "" : ""
                                width: Math.min(implicitWidth, 200); elide: Text.ElideRight
                                color: hover.hovered ? bl.theme.fgWhite : bl.theme.fgDim
                                Behavior on color { ColorAnimation { duration: 160 } }
                                font.family: bl.theme.family; font.pixelSize: 11
                            }
                        }
                        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: (m) => {
                                const k = row.modelData;
                                if (m.button === Qt.RightButton) Qt.callLater(() => bl.notice.forget(k));
                                else { bl.open = false; Qt.callLater(() => bl.notice.replay(k)) }
                            }
                        }
                    }
                }

                Text {                           // dismiss them all
                    Layout.alignment: Qt.AlignRight
                    Layout.topMargin: 6
                    Layout.rightMargin: 6
                    text: "clear all"
                    color: clearHover.hovered ? bl.theme.fgWhite : bl.theme.fgDim
                    Behavior on color { ColorAnimation { duration: 160 } }
                    font.family: bl.theme.family; font.pixelSize: 9; font.letterSpacing: 1.8
                    HoverHandler { id: clearHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { bl.open = false; Qt.callLater(() => bl.notice.clearAll()) } }
                }
            }
        }
    }
}
