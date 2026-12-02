// Theme.qml — the active hwe theme, as `hwe theme apply` renders it for the shell
// (templates/quickshell/hwe/theme.json.j2 → theme.json beside this file). Re-read on
// every apply: the shell recolours live, nothing restarts.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: t

    property var data: ({})
    readonly property var sem: data.sem ?? ({})
    readonly property var font: data.font ?? ({})
    readonly property string name: data.name ?? ""

    function col(k, fb) { return sem[k] ?? fb }
    readonly property color bgDark:   col("bg_dark", "#08080a")
    readonly property color fgDim:    col("fg_dim", "#808080")
    readonly property color fgBright: col("fg_bright", "#b0b0b0")
    readonly property color fgWhite:  col("fg_white", col("fg_bright", "#e0e0e0"))
    readonly property color accent:   col("accent", "#7aa2f7")
    readonly property color urgent:   col("urgent", "#ff5060")
    readonly property string family:  font.family ?? "monospace"
    // Is the fog dark? Then Hyprland's black dim IS the fog colour (LANGUAGE §8.5); a
    // light fog (linen, paper) is laid over the picture by the field instead.
    readonly property bool darkFog:   data.dark_fog ?? true

    FileView {
        path: Quickshell.shellDir + "/theme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { t.data = JSON.parse(text()) } catch (e) { console.warn("hwe: theme.json:", e) } }
    }
}
