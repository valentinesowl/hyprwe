// Mode.qml — a Hyprland submap on the line. While one captures the keys (SUPER+S: the
// session mode takes the number keys), its name and its keys sit at the line's centre,
// as a picker's query does — the line opens around them. Without it a captured key
// would be a trap: nothing on screen would say why the keys stopped working.
import QtQuick
import Quickshell.Hyprland

Item {
    id: md
    required property var theme
    anchors.fill: parent

    property string name: ""
    readonly property bool on: name !== ""
    // what each known submap's keys do; another one shows its name and how to leave
    readonly property var hints: ({ session: "1–9 save  ·  shift 1–9 restore  ·  esc" })

    Connections {
        target: Hyprland
        function onRawEvent(ev) { if (ev.name === "submap") md.name = ev.data === "reset" ? "" : ev.data }
    }

    opacity: on ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    // Field reads it: the line's gap around the words
    property real gap: on ? row.width / 2 + 22 : 0
    Behavior on gap { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.horizontalCenter: parent.horizontalCenter
        height: parent.height
        spacing: 14
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: md.name.toUpperCase()
            color: nameCond.lifted ? md.theme.fgWhite : md.theme.fgDim
            font.family: md.theme.family; font.pixelSize: 10; font.letterSpacing: 2.5
            Cond { id: nameCond; kind: "dim" }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: md.hints[md.name] ?? "esc"
            color: md.theme.fgWhite
            font.family: md.theme.family; font.pixelSize: 12
            Cond { kind: "txt" }
        }
    }
}
