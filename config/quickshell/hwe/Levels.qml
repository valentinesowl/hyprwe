// Levels.qml — the continuous quantities (sound, light, microphone): one source of
// truth for the band icons and the right-edge surface. Every act on a level goes
// through here and emits touched(kind) — the edge surfaces only on such an explicit
// act (keys, click/scroll on an icon or on the edge itself), never because a value
// changed on its own (LANGUAGE.md §2.7, §5 «Правая кромка»).
// kind: "vol" | "light" | "mic"; values 0..1.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Scope {
    id: lv
    signal touched(string kind)

    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }
    readonly property var sink: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var source: Pipewire.defaultAudioSource?.audio ?? null
    readonly property real vol: sink ? sink.volume : 0
    readonly property bool muted: sink ? sink.muted : false
    readonly property real mic: source ? source.volume : 0
    readonly property bool micMuted: source ? source.muted : false

    // brightness: sysfs gives no change events — poll, and update at once on our own acts
    property real bright: -1             // -1 = no backlight (a desktop): no light thread
    Process {
        id: brightProbe
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",");
                if (f.length >= 4) lv.bright = parseInt(f[3]) / 100;
            }
        }
    }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: brightProbe.running = true }

    function has(kind) {
        return kind === "vol" ? sink !== null : kind === "mic" ? source !== null : bright >= 0;
    }
    function value(kind) { return kind === "vol" ? vol : kind === "mic" ? mic : bright }
    function isMuted(kind) { return kind === "vol" ? muted : kind === "mic" ? micMuted : false }

    function set(kind, v) {
        if (!has(kind)) return;
        v = Math.round(Math.max(0, Math.min(1, v)) * 100) / 100;
        if (kind === "vol") { sink.volume = v; if (v > 0) sink.muted = false }
        else if (kind === "mic") { source.volume = v; if (v > 0) source.muted = false }
        else {
            v = Math.max(0.01, Math.round(v * 100) / 100);      // never a black screen
            bright = v;
            Quickshell.execDetached(["brightnessctl", "-q", "set", Math.round(v * 100) + "%"]);
        }
        touched(kind);
    }
    function step(kind, d) { if (has(kind)) set(kind, value(kind) + d) }
    function toggleMute(kind) {
        if (kind === "vol" && sink) sink.muted = !sink.muted;
        else if (kind === "mic" && source) source.muted = !source.muted;
        else return;
        touched(kind);
    }
}
