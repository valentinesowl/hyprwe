//@ pragma UseQApplication
// hwe — the desktop shell in the fog language (docs: README «The desktop»).
// One fog field per screen on the Bottom layer: the shell draws the wallpaper itself
// and lays fog (blur + bg_dark tint, no edges) into the pixels windows leave free:
// the top band and the gaps around the focused window. Plus a transparent strip on
// top that only reserves the band's exclusive zone, and the right-edge levels surface.
// The shell is also the notification server, the volume / brightness / mic surface,
// the launcher and every hwe picker (Picker.qml).
//
// Started by `hwe shell start` (Hyprland autostart): quickshell -c hwe.
// The compositor side of the language (border, workspace animation, the keys
// that lead here) lives in config/hypr and the generated theme.lua.
// UseQApplication (line 1): tray / NetworkManager menus are platform menus and need it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Notifications

ShellRoot {
    id: root

    Theme { id: hweTheme }
    Binding { target: Density; property: "theme"; value: hweTheme }
    Levels { id: hweLevels }

    Variants {
        id: fields
        model: Quickshell.screens
        Field { theme: hweTheme; levels: hweLevels; picker: hwePicker; quiet: root.quiet; onQuietOff: root.setQuiet(false) }
    }

    // ───────────────────────── do not disturb (SUPER+SHIFT+N, `fog quiet`)
    // While on, a notice is not told: it goes straight to a bead, as a missed one does.
    // A critical one still is (a battery about to die is not a disturbance). Kept in
    // Quickshell's state dir, so a reload or a restart keeps the quiet.
    property bool quiet: false
    function setQuiet(on) { quiet = on; quietFile.setText(on ? "1" : "0") }
    FileView {
        id: quietFile
        path: Quickshell.statePath("quiet")
        printErrors: false
        onLoaded: root.quiet = text().trim() === "1"
    }

    // ───────────────────────── the launcher and every hwe picker
    // scripts/pick.py hands each hwe call here; the launcher opens by itself.
    Picker { id: hwePicker; theme: hweTheme }
    IpcHandler {
        target: "picker"
        function ping(): void {}
        function pending(path: string): bool { return hwePicker.waiting && hwePicker.replyPath === path }
        function open(path: string): void { hwePicker.openSpec(path) }
        function apps(): void { hwePicker.openApps() }
        function close(): void { hwePicker.dismiss() }
    }
    Variants {
        model: Quickshell.screens
        Reserve {}
    }
    Variants {
        model: Quickshell.screens
        Edge { theme: hweTheme; levels: hweLevels }
    }

    // ───────────────────────── the focused screen's line
    function fieldNow() {
        const name = Hyprland.focusedMonitor?.name;
        for (const f of fields.instances) if (f.screen && f.screen.name === name) return f;
        return fields.instances[0] ?? null;
    }
    IpcHandler {
        target: "fog"
        // answer the notice on screen (Super+Enter): its underlined word
        function answer(): void { root.fieldNow()?.answer() }
        // long work on the line (`hwe update`): progress <label> <0..100> …; progressdone <text>
        function progress(label: string, pct: int): void { root.fieldNow()?.progress(label, pct) }
        function progressdone(text: string): void { root.fieldNow()?.progressDone(text) }
        // do not disturb: toggle
        function quiet(): void { root.setQuiet(!root.quiet) }
    }

    // ───────────────────────── notifications: told on the focused screen's line
    function oneLine(s) {
        return String(s || "").replace(/<[^>]*>/g, "").split("\n").map(x => x.trim()).filter(x => x)[0] ?? "";
    }
    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: false
        persistenceSupported: false
        onNotification: (nt) => {
            nt.tracked = true;
            const f = root.fieldNow();
            if (!f) return;
            const def = nt.actions.find(a => a.identifier === "default");
            const it = {
                app: nt.appName,
                title: root.oneLine(nt.summary),
                body: root.oneLine(nt.body),
                level: nt.urgency === NotificationUrgency.Critical ? "critical"
                     : nt.urgency === NotificationUrgency.Low ? "low" : "normal",
                transient: nt.transient,           // not to be kept: no bead
                at: Date.now(),
                actions: nt.actions.filter(a => a.identifier !== "default").slice(0, 2)
                                   .map(a => ({ text: a.text, invoke: () => a.invoke() })),
                open: def ? (() => def.invoke()) : null,
                // told: let the sender know — expired, or dismissed when answered
                // (an invoked action has already closed a non-resident notification)
                done: (answered) => { if (!nt.tracked) return; if (answered) nt.dismiss(); else nt.expire() },
            };
            nt.closed.connect(() => f.withdraw(it));
            // carried over from before a shell reload: already told — straight to a bead;
            // so is everything but a critical one while quiet (a transient one just expires)
            if (root.quiet && !nt.lastGeneration && it.level !== "critical") {
                if (it.transient) nt.expire(); else f.stash(it);
            } else if (nt.lastGeneration) f.stash(it); else f.post(it);
        }
    }

    // ───────────────────────── levels: keys → here (quickshell ipc -c hwe call levels up vol)
    IpcHandler {
        target: "levels"
        function up(kind: string): void { hweLevels.step(kind, 0.05) }
        function down(kind: string): void { hweLevels.step(kind, -0.05) }
        function mute(kind: string): void { hweLevels.toggleMute(kind) }
        function reveal(kind: string): void { hweLevels.touched(kind) }   // ("show" is an ipc subcommand)
    }
}
