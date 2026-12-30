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
    readonly property string atmosphere: data.atmosphere ?? "off"
    readonly property bool motion: data.motion ?? true
    readonly property string name: data.name ?? ""

    function col(k, fb) { return sem[k] ?? fb }
    readonly property color bgDark:   col("bg_dark", "#08080a")
    readonly property color fgDim:    col("fg_dim", "#808080")
    readonly property color fgBright: col("fg_bright", "#b0b0b0")
    readonly property color fgWhite:  col("fg_white", col("fg_bright", "#e0e0e0"))
    readonly property color accent:   col("accent", "#7aa2f7")
    readonly property color urgent:   col("urgent", "#ff5060")
    readonly property string family:  font.family ?? "monospace"

    // Short labels have a voice of their own. Keep long, editable and
    // column-aligned text in the working mono. Older theme.json files
    // and themes without an atmosphere keep the original band.
    readonly property var heading: data.typography?.heading
    readonly property var digits: data.typography?.clock
    readonly property font clockFont: Qt.font({
        family: family, pixelSize: digits ? 15 : 13,
        weight: digits?.weight ?? Font.Medium,
        letterSpacing: digits ? digits.spacing * 15 / 21 : 0.5
    })
    readonly property font dateFont: Qt.font({
        family: family, pixelSize: 11,
        weight: digits?.weight ?? Font.Normal,
        letterSpacing: digits ? 0.6 + digits.spacing * 0.6 : 2
    })
    function headingFont(scale, baseSpacing, track = 0) {
        const h = heading;
        if (!h) return Qt.font({
            family: family, pixelSize: 10, capitalization: Font.AllUppercase,
            letterSpacing: baseSpacing + track
        });
        const size = Math.max(12, Math.round(h.size * scale));
        return Qt.font({
            family: h.family ?? family, pixelSize: size, weight: h.weight,
            italic: h.italic, capitalization: h.caps ? Font.AllUppercase : Font.MixedCase,
            letterSpacing: h.spacing * size / h.size + track
        });
    }
    readonly property font promptFont: headingFont(0.9, 2.5)
    readonly property font labelFont: headingFont(0.6, 2)

    readonly property font noticeFont: heading ? labelFont : Qt.font({
        family: family, pixelSize: 12, weight: Font.Medium
    })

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
