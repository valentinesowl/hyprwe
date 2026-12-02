// Density.qml — adaptive fog density (LANGUAGE.md §6). Fog is the readability regulator:
// under every word it condenses exactly as much as the picture beneath that word needs
// for 4.5:1, and no more. The map (density.py) is recomputed when the wallpaper or the
// theme's colours change; words ask need() for their own patch (Cond.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: dn
    property var map: null
    property string wall: ""
    property var theme: null
    property int w: 1920
    property int h: 1080

    readonly property string key: wall && theme
        ? [wall, w, h, theme.bgDark, theme.fgWhite, theme.fgDim].join("|") : ""
    onKeyChanged: if (key) { if (probe.running) again = true; else run() }
    property bool again: false
    function run() {
        probe.command = ["python3", "-I", Quickshell.shellDir + "/density.py", wall, String(w), String(h),
                         String(theme.bgDark), String(theme.fgWhite), String(theme.fgDim)];
        probe.running = true;
    }
    Process {
        id: probe
        stdout: StdioCollector {
            onStreamFinished: {
                try { dn.map = JSON.parse(text) }
                catch (e) { console.warn("hwe: density map failed for", dn.wall) }
            }
        }
        onExited: if (dn.again) { dn.again = false; dn.run() }
    }

    // fog already lying where a word sits, from the surface it lives on
    function noteBase(x0, x1) {                               // the notice's own haze
        const c = w / 2, d = Math.max(Math.abs(x0 - c), Math.abs(x1 - c));
        return d <= 180 ? 0.9 : d >= 450 ? 0 : 0.9 * (450 - d) / 270;
    }
    function edgeBase(x, y) {                                 // Edge.qml's cloud (0.6, plateau 0.3)
        const top = 30, ch = h - top;
        const r = Math.hypot((x - w) / 260, (y - top - ch / 2) / (ch / 2));
        const t = Math.max(0, Math.min(1, (r - 0.3) / 0.7));
        return 0.6 * (1 - t * t * (3 - 2 * t));
    }

    // Windows on the shown workspace: over the edge a word often lies on a window, not on
    // the picture — the window's own translucent background (theme window alpha) already
    // darkens it like fog. Refreshed when the edge surfaces (Edge.qml).
    property var wins: []
    readonly property real winAlpha: 0.75
    function refreshWins() { if (!winProbe.running) winProbe.running = true }
    Process {
        id: winProbe
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                let cs; try { cs = JSON.parse(text) } catch (e) { return }
                const ws = Hyprland.focusedWorkspace?.id;
                dn.wins = cs.filter(c => c.mapped && !c.hidden && c.workspace && c.workspace.id === ws)
                            .map(c => ({ x: c.at[0], y: c.at[1], w: c.size[0], h: c.size[1] }));            }
        }
    }
    function onWindow(x, y) {
        for (const r of wins) if (x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h) return true;
        return false;
    }

    // { req: alpha the picture needs in total, local: what this word adds on top }
    function need(kind, surface, x0, y0, x1, y1) {
        const m = map;
        if (!m) return { req: 0, local: 0 };
        const C = m.cell;
        let req = 0, base = 0;
        if (y1 <= 34) {
            const row = m.top[kind];
            for (let c = Math.max(0, Math.floor(x0 / C)); c <= Math.min(row.length - 1, Math.floor(x1 / C)); c++)
                req = Math.max(req, row[c]);
            // the band tint fades downward (55% at the top → 0 at 34px): the word's
            // lowest row has the least of it — that row decides
            base = 0.55 * Math.max(0, 1 - y1 / 34);
        } else if (x1 >= m.edgeX) {
            const g = m.edge[kind];
            for (let r = Math.max(0, Math.floor((y0 - m.edgeY) / C)); r <= Math.min(g.length - 1, Math.floor((y1 - m.edgeY) / C)); r++)
                for (let c = Math.max(0, Math.floor((x0 - m.edgeX) / C)); c <= Math.min(g[0].length - 1, Math.floor((x1 - m.edgeX) / C)); c++)
                    req = Math.max(req, g[r][c]);
        }
        const extra = surface === "note" ? noteBase(x0, x1)
                    : surface === "edge" ? edgeBase((x0 + x1) / 2, (y0 + y1) / 2) : 0;
        base = 1 - (1 - base) * (1 - extra);
        // under a window: every corner of the word must be on one (else the picture shows)
        if (surface === "edge" && onWindow(x0, y0) && onWindow(x1, y0) && onWindow(x0, y1) && onWindow(x1, y1))
            base = 1 - (1 - base) * (1 - winAlpha);
        return { req: req, local: req <= base ? 0 : 1 - (1 - req) / (1 - base) };
    }
}
