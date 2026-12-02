// Tray.qml — the tray folded into one sign (LANGUAGE.md §2.6: nothing occupies the
// band without an explicit act). At rest: one dim sign. Click it and the application
// icons surface from the fog leftwards along the band (the band line retreats under
// them); click an icon to activate it, right-click for its menu. Click the sign again,
// or leave it alone for 6s, and they sink back into the fog. An item asking for
// attention makes the sign smoulder in `urgent`.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray

Row {
    id: tray
    required property var theme
    required property var fogMenu         // FogMenu: menus in the fog, above windows
    property bool open: false
    spacing: 10
    height: parent ? parent.height : 30

    readonly property var items: SystemTray.items.values
    readonly property bool calling: {
        for (const it of items) if (it.status === Status.NeedsAttention) return true;
        return false;
    }

    function poke() { if (open) idle.restart() }
    Timer { id: idle; interval: 6000; onTriggered: tray.open = false }
    onOpenChanged: if (open) idle.restart(); else idle.stop()

    // the icons, surfacing right-to-left from the sign
    Repeater {
        model: tray.open ? tray.items : []
        Item {
            id: cell
            required property var modelData
            required property int index
            width: 14; height: tray.height
            opacity: 0
            Component.onCompleted: appear.start()
            NumberAnimation {
                id: appear; target: cell; property: "opacity"; to: 1
                duration: 500; easing.type: Easing.OutCubic
            }
            IconImage {
                anchors.centerIn: parent
                implicitSize: 14
                source: cell.modelData.icon
                asynchronous: true
                opacity: 0.7                  // colorization keeps the icon's own lightness
                // quiet like the other icons: no colour, toned to fg_dim (colour only —
                // no blur, so the layer stays transparent around the glyph)
                layer.enabled: true
                layer.effect: MultiEffect {
                    saturation: -1.0
                    colorization: 1.0
                    colorizationColor: tray.theme.fgDim
                }
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -3
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (m) => {
                    tray.poke();
                    const it = cell.modelData;
                    if (m.button === Qt.RightButton || it.onlyMenu) {
                        if (!it.hasMenu) return;
                        tray.fogMenu.openAt(it.menu, cell.mapToItem(null, cell.width, 0).x);
                    } else {
                        it.activate();
                    }
                }
                onWheel: (w) => { tray.poke(); cell.modelData.scroll(w.angleDelta.y, false) }
            }
        }
    }

    // the sign
    Text {
        id: sign
        anchors.verticalCenter: parent.verticalCenter
        visible: tray.items.length > 0
        text: tray.open ? "\u{f0142}" : "\u{f01d8}"      // chevron-right when open, dots at rest
        color: tray.calling && !tray.open ? tray.theme.urgent : sc.lifted ? tray.theme.fgWhite : tray.theme.fgDim
        Cond { id: sc; kind: "dim" }
        font.family: tray.theme.font.icon_family ?? "Symbols Nerd Font Mono"
        font.pixelSize: 11
        SequentialAnimation on opacity {
            running: tray.calling && !tray.open
            loops: Animation.Infinite
            NumberAnimation { to: 0.45; duration: 1200; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0; duration: 1200; easing.type: Easing.InOutSine }
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: tray.open = !tray.open
        }
    }
}
