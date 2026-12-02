// Reserve.qml — an invisible, click-through strip that only reserves the band's
// exclusive zone (the full-screen field cannot: it is anchored to all four edges).
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    required property var modelData
    screen: modelData
    anchors { top: true; left: true; right: true }
    implicitHeight: 30
    exclusiveZone: 30
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "hwe-fog-reserve"
}
