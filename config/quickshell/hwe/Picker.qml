// Picker.qml — choosing, in the fog (LANGUAGE.md §5 «Выбор»): the launcher and every
// hwe picker (center, power, clipboard, keys, wallpaper, theme). hwe asks through
// scripts/pick.py: a spec file over IPC (`picker open <spec.json>`), the answer comes
// back through the FIFO the spec names. The launcher needs no caller: `picker apps`.
// A call while a choice is open closes it (the key that opened it, pressed again).
//
// spec: { prompt, mesg, warn, look: list|report|keys|clip|themes|walls, input, list,
//         custom, index, selected, items: [{ text, icon, meta, current }], reply }
//
// In the launcher a query that starts with "=" is arithmetic: the result is the one row,
// Enter copies it (wl-copy).
//
// The query is written ON the band line, at its centre (the line opens around it, as
// for a notice); a message under the band; the list surfaces below from a dense haze —
// words, the chosen one white with a dot of accent light; pictures for wallpapers and
// themes. The rest of the screen fogs over a little. Not a box anywhere.
// Keys: type to filter · ↑↓ / Tab / PgUp PgDn (and ←→ among pictures) · Enter · Esc;
// a deletable list (spec.deletable — the clipboard): Del forgets a row, Shift+Del all.
// Mouse: pointing moves the choice (inside the open picker), click chooses, wheel
// scrolls, a click outside cancels.
// Overlay layer, exclusive keyboard while open. A chain (center → submenu) does not
// blink: the next open within a moment takes over the fading picker.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: pk
    required property var theme

    property var target: Quickshell.screens[0]
    screen: target
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hwe-picker"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: shown || fade > 0.01

    readonly property int bandH: 30
    readonly property real lineY: 15.5

    // ───────────────────────── state
    property bool shown: false
    property real fade: shown ? 1 : 0
    Behavior on fade { NumberAnimation { duration: pk.shown ? 220 : 180; easing.type: Easing.OutCubic } }
    property var spec: ({})
    property string mode: "dmenu"
    property var items: []                 // { text, raw, sub, icon, idx, entry, hay }
    property var shownItems: []
    property int sel: 0
    property string replyPath: ""
    property bool waiting: false           // a choice is open and nobody has answered yet
    readonly property bool hasList: spec.list !== false
    readonly property bool hasInput: spec.input !== false
    readonly property string look: spec.look || "list"
    readonly property bool scenic: look === "themes" && items.some(i => i.scene)
    readonly property bool grid: !scenic && (look === "themes" || look === "walls") && items.some(i => i.icon)
    readonly property bool wide: look === "keys" || look === "report"
    readonly property real listW: wide ? 880 : mode === "drun" ? 460 : look === "clip" ? 640 : 560
    readonly property int maxRows: wide ? 18 : 10
    readonly property real rowH: wide ? 20 : 26

    function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // ───────────────────────── open / answer
    // read on onLoaded: right after a path change text() still returns the PREVIOUS file
    // (each picker came up with the last one's content, the first with nothing)
    FileView {
        id: specFile
        printErrors: false
        onLoaded: { let s; try { s = JSON.parse(text()) } catch (e) { return } pk.applySpec(s) }
    }
    function openSpec(path) { if (specFile.path === path) specFile.reload(); else specFile.path = path }
    function openApps() {
        if (waiting) { answer(1, ""); return }                // pressed again: close
        applySpec({ mode: "drun", prompt: "apps" });
    }
    function applySpec(s) {
        if (waiting) {                                         // pressed again: close both
            answer(1, "");
            reply(s.reply || "", 1, "");
            return;
        }
        handOff.stop();
        if (stageLoader.item) {
            stageLoader.item.choices = {};
            stageLoader.item.effects = true;
        }
        spec = s;
        mode = s.mode || "dmenu";
        replyPath = s.reply || "";
        waiting = true;
        const name = Hyprland.focusedMonitor?.name;
        for (const sc of Quickshell.screens) if (sc.name === name) target = sc;
        if (mode === "drun") items = apps();
        else items = (s.items || []).map((it, i) => {
            const cur = !!it.current;                       // the current one: a quiet dot
            const shown = shownText(it.text);
            return { text: shown, raw: it.text, current: cur,
                     scene: it.scene || null, sub: "", icon: it.icon || "", idx: i,
                     hay: (it.text + " " + shown + " " + (it.meta || "")).toLowerCase() };
        });
        input.text = "";
        refilter();
        // no `selected` given: start on the current one, else the first
        const cur = items.findIndex(it => it.current);
        sel = Math.max(0, Math.min(shownItems.length - 1, s.selected ?? (cur >= 0 ? cur : 0)));
        shown = true;
        input.forceActiveFocus();
        Qt.callLater(() => { if (view.item) view.item.positionViewAtIndex(sel, ListView.Center) });
    }
    function shownText(t) {
        if (look === "clip") {
            t = t.replace(/^\d+\t/, "");                                      // cliphist ids
            const m = /^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/.exec(t);  // a picture
            if (m) return "image  ·  " + m[2] + " " + m[3] + "×" + m[4] + "  ·  " + m[1];
        }
        return t.replace(/\t/g, "   ");
    }
    // DesktopEntries scans lazily on first access (the first open came up empty): touch it
    // at start, and refresh an open launcher when the scan lands
    readonly property var appList: DesktopEntries.applications.values
    onAppListChanged: if (shown && mode === "drun") { items = apps(); refilter() }
    // how often each app was started here: the launcher opens
    // with the habitual ones first. Kept in Quickshell's state dir, never in ~/.config.
    property var launches: ({})
    FileView {
        id: history
        path: Quickshell.statePath("launches.json")
        atomicWrites: true
        printErrors: false
        onLoaded: { try { pk.launches = JSON.parse(text()) || {} } catch (e) { pk.launches = {} } }
    }
    function remember(e) {
        const l = Object.assign({}, launches), k = e.id || e.name;
        l[k] = (l[k] || 0) + 1;
        launches = l;
        history.setText(JSON.stringify(l));
    }
    function apps() {
        const out = [];
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay) continue;
            const gen = e.genericName && e.genericName !== e.name ? e.genericName : "";
            const ic = !e.icon ? Quickshell.iconPath("application-x-executable")
                     : e.icon.startsWith("/") ? "file://" + e.icon
                     : Quickshell.iconPath(e.icon, "application-x-executable");
            out.push({ text: e.name, raw: e.name, sub: gen, icon: "", appIcon: ic, entry: e,
                       uses: launches[e.id || e.name] || 0,
                       hay: [e.name, e.genericName, e.comment, (e.keywords || []).join(" "),
                             (e.categories || []).join(" ")].join(" ").toLowerCase() });
        }
        out.sort((a, b) => (b.uses - a.uses) || a.text.localeCompare(b.text));
        out.forEach((it, i) => it.idx = i);
        return out;
    }
    // every word somewhere (case-insensitive); the launcher
    // also ranks names that start with the query first
    function refilter() {
        if (calcMode) {                   // "=expr" in the launcher: one row, the result
            const v = calc(input.text.slice(1));
            shownItems = v === null ? [] : [{ text: fmt(v), raw: fmt(v), calc: true, idx: 0,
                sub: Number.isInteger(v) && Math.abs(v) < 2 ** 53 && input.text.slice(1).trim() !== fmt(v)
                     ? (v < 0 ? "-0x" : "0x") + Math.abs(v).toString(16) : "" }];
            return;
        }
        const q = input.text.toLowerCase(), toks = q.split(/\s+/).filter(t => t);
        if (!toks.length) { shownItems = items; return }
        const hit = items.filter(it => toks.every(t => it.hay.includes(t)));
        if (mode === "drun") {
            const rank = (it) => { const n = it.text.toLowerCase(); return n.startsWith(toks[0]) ? 0 : n.includes(toks[0]) ? 1 : 2 };
            hit.sort((a, b) => rank(a) - rank(b) || a.idx - b.idx);   // idx already carries the habit
        }
        shownItems = hit;
    }
    // ───────────────────────── the calculator: "=" opens it in the launcher
    // Arithmetic only, by its own parser (never eval): + - * / % ^ (right-assoc), unary
    // minus, parentheses, 0x/0b literals, 1e3, pi; a comma reads as the decimal point.
    // null for anything unfinished or not finite — the list is simply empty then.
    readonly property bool calcMode: mode === "drun" && input.text.startsWith("=")
    function calc(src) {
        const s = src.replace(/\*\*/g, "^").replace(/,/g, ".").replace(/\s+/g, "").toLowerCase();
        let i = 0;
        function atom() {
            if (s[i] === "(") { i++; const v = expr(); if (s[i] !== ")") throw 0; i++; return v }
            if (s.startsWith("pi", i)) { i += 2; return Math.PI }
            const m = /^(0x[0-9a-f]+|0b[01]+|(\d+\.?\d*|\.\d+)(e[+-]?\d+)?)/.exec(s.slice(i));
            if (!m) throw 0;
            i += m[0].length;
            const t = m[0];
            return t.startsWith("0x") ? parseInt(t.slice(2), 16) : t.startsWith("0b") ? parseInt(t.slice(2), 2) : parseFloat(t);
        }
        function unary() {
            if (s[i] === "-") { i++; return -unary() }
            if (s[i] === "+") { i++; return unary() }
            const b = atom();
            if (s[i] === "^") { i++; return Math.pow(b, unary()) }
            return b;
        }
        function term() {
            let v = unary();
            while (s[i] === "*" || s[i] === "/" || s[i] === "%") {
                const op = s[i++], r = unary();
                v = op === "*" ? v * r : op === "/" ? v / r : v % r;
            }
            return v;
        }
        function expr() {
            let v = term();
            while (s[i] === "+" || s[i] === "-") { const op = s[i++], r = term(); v = op === "+" ? v + r : v - r }
            return v;
        }
        try {
            if (s === "") return null;
            const v = expr();
            return i === s.length && isFinite(v) ? v : null;
        } catch (e) { return null }
    }
    function fmt(v) {
        if (Number.isSafeInteger(v)) return String(v);
        const p = Number(v.toPrecision(12));          // 0.1+0.2 → 0.3; never invented zeros:
        return Math.abs(p) >= 1e15 ? p.toExponential() : String(p);    // big ones in e-notation
    }

    function move(d) {
        if (!shownItems.length) return;
        if (scenic) {
            const n = shownItems.length;
            sel = (sel + d % n + n) % n;
            return;
        }
        sel = Math.max(0, Math.min(shownItems.length - 1, sel + d));
        if (view.item) view.item.positionViewAtIndex(sel, ListView.Contain);
    }
    function accept() {
        if (!hasList) { answer(0, input.text); return }
        const it = shownItems[sel];
        if (!it) {
            if (spec.custom && mode === "dmenu" && input.text !== "") answer(0, input.text);
            return;
        }
        if (it.calc) { Quickshell.execDetached(["wl-copy", "--", it.raw]); answer(0, ""); return }
        if (mode === "drun") { launch(it.entry); answer(0, ""); return }
        if (scenic && stageLoader.item?.walls.length) {
            answer(0, it.idx + ":" + stageLoader.item.picture);
            return;
        }
        answer(0, spec.index ? String(it.idx) : it.raw);
    }
    function launch(e) {
        remember(e);
        const cmd = e.command || [];
        if (!cmd.length) { e.execute(); return }
        Quickshell.execDetached({
            command: e.runInTerminal ? ["kitty", "-e", ...cmd] : cmd,
            workingDirectory: e.workingDirectory || Quickshell.env("HOME") });
    }
    // write the answer to the caller's FIFO (only if it is still there and read —
    // `timeout`: never a writer hanging on a FIFO nobody reads)
    function reply(path, code, text) {
        if (path)
            Quickshell.execDetached(["timeout", "3", "sh", "-c",
                '[ -p "$3" ] && printf "%s\\n%s" "$1" "$2" > "$3"', "sh", String(code), text, path]);
    }
    function answer(code, text) {
        reply(replyPath, code, text);
        replyPath = "";
        waiting = false;
        handOff.restart();
    }
    // closed from outside (pick.py interrupted, `picker close`): a cancel — a caller
    // still reading gets its answer, a gone one is skipped by the writer's guard
    function dismiss() { answer(1, "") }
    // a moment before fading: a chained next picker takes over without a blink
    Timer { id: handOff; interval: 140; onTriggered: if (!pk.waiting) pk.shown = false }

    // ───────────────────────── the fog: a little over everything, dense under the words
    Rectangle {
        anchors.fill: parent
        visible: !pk.scenic
        color: pk.rgba(pk.theme.bgDark, 0.28)
        opacity: pk.fade
    }
    ShaderEffect {                       // under the query, on the band (as a notice's fog)
        opacity: pk.fade * (pk.onLine ? 1 : 0)
        x: pk.width / 2 - 450; y: pk.lineY - 70
        width: 900; height: 140
        property vector2d sizev: Qt.vector2d(width, height)
        property vector2d centerv: Qt.vector2d(450, 70)
        property vector2d radiiv: Qt.vector2d(450, 70)
        property color tone: pk.theme.bgDark
        property real plateau: 0.4
        property real strength: 0.92
        fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
    }
    ShaderEffect {                       // under the message and the list
        anchors.fill: parent
        opacity: pk.fade
        visible: !pk.scenic
        readonly property real h: body.height
        property vector2d sizev: Qt.vector2d(width, height)
        property vector2d centerv: Qt.vector2d(width / 2, body.y + h / 2)
        property vector2d radiiv: Qt.vector2d(body.width / 2 + 170, h / 2 + 110)
        property color tone: pk.theme.bgDark
        property real plateau: 0.72
        property real strength: 0.93
        fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
    }

    // a click outside the words cancels; the wheel scrolls anywhere
    MouseArea {
        anchors.fill: parent
        enabled: pk.shown
        onClicked: pk.answer(1, "")
        onWheel: (e) => pk.move((e.angleDelta.y > 0 ? -1 : 1) * (pk.grid ? view.cols : 1))   // pictures: a row
    }

    Loader {
        id: stageLoader
        anchors.fill: parent
        anchors.topMargin: pk.bandH
        active: pk.scenic && pk.visible
        opacity: pk.fade
        sourceComponent: ThemeStage { picker: pk }
    }

    // ───────────────────────── the query, on the line
    Row {
        id: query
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0; height: pk.bandH
        spacing: 14
        opacity: pk.fade
        Text {
            id: promptText
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: pk.calcMode ? "Calc" : pk.spec.prompt || (pk.mode === "drun" ? "Apps" : "")
            textFormat: Text.PlainText
            width: Math.min(implicitWidth, pk.width * 0.45)
            elide: Text.ElideRight
            color: pk.theme.heading ? pk.theme.fgBright : pk.theme.fgDim
            font: pk.theme.promptFont
        }
        Item {                            // stays visible even without input: it holds the keys
            anchors.verticalCenter: parent.verticalCenter
            opacity: pk.hasInput ? 1 : 0
            width: pk.hasInput ? Math.max(2, input.contentWidth + 2) : 0; height: 18
            TextInput {
                id: input
                anchors.fill: parent
                readOnly: !pk.hasInput
                color: pk.theme.fgWhite
                selectionColor: pk.rgba(pk.theme.accent, 0.35)
                font.family: pk.theme.family; font.pixelSize: 13; font.weight: Font.Medium
                verticalAlignment: TextInput.AlignVCenter
                onTextChanged: { pk.refilter(); pk.sel = 0; if (view.item) view.item.positionViewAtIndex(0, ListView.Beginning) }
                cursorDelegate: Rectangle {         // the caret: a breathing thread of accent light
                    width: 1.5; height: 15; color: pk.theme.accent
                    SequentialAnimation on opacity {
                        loops: Animation.Infinite; running: pk.shown
                        NumberAnimation { to: 0.25; duration: 700; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                    }
                }
                Keys.onPressed: (e) => {
                    const k = e.key;
                    if (k === Qt.Key_Escape) { pk.answer(1, ""); e.accepted = true }
                    // a deletable list (the clipboard): Shift+Del clears it all, Del forgets
                    // the chosen row — unless Del still has query text to delete forward
                    else if (k === Qt.Key_Delete && pk.spec.deletable && (e.modifiers & Qt.ShiftModifier)) { pk.answer(11, ""); e.accepted = true }
                    else if (k === Qt.Key_Delete && pk.spec.deletable && input.cursorPosition === input.text.length) {
                        const it = pk.shownItems[pk.sel];
                        if (it) pk.answer(10, it.raw);
                        e.accepted = true;
                    }
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter) { pk.accept(); e.accepted = true }
                    else if (k === Qt.Key_Down || k === Qt.Key_Tab) { pk.move(pk.grid && k === Qt.Key_Down ? view.cols : 1); e.accepted = true }
                    else if (k === Qt.Key_Up || k === Qt.Key_Backtab) { pk.move(pk.grid && k === Qt.Key_Up ? -view.cols : -1); e.accepted = true }
                    else if (k === Qt.Key_PageDown) { pk.move(pk.maxRows); e.accepted = true }
                    else if (k === Qt.Key_PageUp) { pk.move(-pk.maxRows); e.accepted = true }
                    else if (pk.scenic && stageLoader.item && (k === Qt.Key_Left || k === Qt.Key_Right)
                             && (!input.text || (e.modifiers & Qt.AltModifier))) {
                        stageLoader.item.stepWall(k === Qt.Key_Right ? 1 : -1);
                        e.accepted = true;
                    }
                    else if (pk.scenic && stageLoader.item && k === Qt.Key_A && (e.modifiers & Qt.AltModifier)) {
                        stageLoader.item.effects = !stageLoader.item.effects;
                        e.accepted = true;
                    }
                    else if (pk.grid && k === Qt.Key_Right && input.text === "") { pk.move(1); e.accepted = true }
                    else if (pk.grid && k === Qt.Key_Left && input.text === "") { pk.move(-1); e.accepted = true }
                }
            }
        }
    }
    // the line opens only where there are words on it
    readonly property bool onLine: hasInput || promptText.text !== ""
    property real gap: shown && onLine ? query.width / 2 + 22 : 0     // Field reads it
    Behavior on gap { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

    // ───────────────────────── message + list
    Column {
        id: body
        visible: !pk.scenic
        anchors.horizontalCenter: parent.horizontalCenter
        y: pk.bandH + 16
        width: pk.grid ? view.width : pk.listW
        spacing: 14
        opacity: pk.fade
        transform: Translate { y: (1 - pk.fade) * -8 }

        Row {                             // the message: dim; a warning (confirm) gets a dot of urgent light
            anchors.horizontalCenter: parent.horizontalCenter
            visible: (pk.spec.mesg || "") !== ""
            spacing: 10
            Rectangle {
                visible: !!pk.spec.warn
                anchors.verticalCenter: parent.verticalCenter
                width: 5; height: 5; radius: 2.5; color: pk.theme.urgent
                layer.enabled: true
                layer.effect: MultiEffect { shadowEnabled: true; shadowColor: pk.theme.urgent; shadowBlur: 0.6; blurMax: 8 }
            }
            Text {
                text: (pk.spec.mesg || "").replace(/<[^>]*>/g, "")
                horizontalAlignment: Text.AlignHCenter
                color: pk.spec.warn ? pk.theme.fgWhite : pk.theme.fgDim
                font.family: pk.theme.family; font.pixelSize: 10; font.letterSpacing: 1.6
                lineHeight: 1.3
            }
        }

        Loader {
            id: view
            anchors.horizontalCenter: parent.horizontalCenter
            active: pk.hasList && !pk.scenic
            // pictures keep their shape: theme previews are square, wallpapers 16:9
            readonly property bool square: pk.look === "themes"
            readonly property real picW: square ? 150 : 216
            readonly property real picH: square ? 150 : 121
            readonly property int cols: pk.grid ? Math.max(1, Math.min(square ? 6 : 4, pk.shownItems.length)) : 1
            sourceComponent: pk.grid ? gridComp : listComp
        }
    }

    // ───────────────────────── the clipboard: the chosen picture, beside the list
    // It surfaces from the fog to the right of the words while an image row is the
    // chosen one (hwe clip hands the decoded file after the row).
    readonly property string clipPic: look === "clip" && shownItems[sel] ? shownItems[sel].icon || "" : ""
    Item {
        id: clipPreview
        readonly property real boxW: 360
        readonly property real boxH: 240
        x: Math.min(body.x + body.width + 36, pk.width - boxW - 24)     // a narrow screen: over the list's end
        y: body.y + (pk.spec.mesg ? 30 : 0)
        width: boxW; height: boxH
        opacity: pk.fade * (pk.clipPic !== "" && clipImg.status === Image.Ready ? 1 : 0)
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        visible: opacity > 0.01
        ShaderEffect {                   // its own patch of dense haze, no edge
            x: -90; y: -70; width: parent.width + 180; height: parent.height + 140
            property vector2d sizev: Qt.vector2d(width, height)
            property vector2d centerv: Qt.vector2d(width / 2, height / 2)
            property vector2d radiiv: Qt.vector2d(width / 2, height / 2)
            property color tone: pk.theme.bgDark
            property real plateau: 0.6
            property real strength: 0.93
            fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
        }
        Image {
            id: clipImg
            anchors.left: parent.left; anchors.top: parent.top
            width: parent.boxW; height: parent.boxH
            horizontalAlignment: Image.AlignLeft; verticalAlignment: Image.AlignTop
            source: pk.clipPic ? "file://" + pk.clipPic : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true; smooth: true; mipmap: true
            sourceSize.width: 720
        }
    }

    // fade a delegate near the viewport edge, only where the view continues
    function edgeFade(v, y, h) {
        return Math.min(v.atYBeginning ? 1 : Math.max(0, Math.min(1, (y - v.contentY) / 24)),
                        v.atYEnd ? 1 : Math.max(0, Math.min(1, (v.contentY + v.height - y - h) / 24)));
    }

    Component {
        id: listComp
        ListView {
            id: lv
            width: pk.listW
            height: Math.min(pk.shownItems.length, pk.maxRows) * pk.rowH
            model: pk.shownItems
            currentIndex: pk.sel
            clip: true
            interactive: false
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool on: index === pk.sel
                width: lv.width; height: pk.rowH
                opacity: pk.edgeFade(lv, y, height)
                Rectangle {                 // the chosen one: a dot of accent light
                    x: 2; anchors.verticalCenter: parent.verticalCenter
                    width: 4; height: 4; radius: 2
                    color: pk.theme.accent
                    opacity: row.on ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                    layer.enabled: true
                    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: pk.theme.accent; shadowBlur: 0.6; blurMax: 8 }
                }
                // the app's icon: full colour when chosen; the rest quiet (dimmer, greyer)
                Image {
                    id: appIcon
                    visible: !!row.modelData.appIcon
                    x: 14; anchors.verticalCenter: parent.verticalCenter
                    width: 18; height: 18
                    source: row.modelData.appIcon || ""
                    sourceSize: Qt.size(36, 36)
                    asynchronous: true; smooth: true
                    opacity: row.on ? 1 : 0.55
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                    layer.enabled: true
                    layer.effect: MultiEffect { saturation: row.on ? 0 : -0.7 }
                }
                Row {
                    x: appIcon.visible ? 42 : 16; anchors.verticalCenter: parent.verticalCenter
                    spacing: 14
                    width: parent.width - x
                    Text {
                        id: main
                        text: row.modelData.text
                        width: Math.min(implicitWidth, parent.width)      // the name first; the description yields
                        elide: Text.ElideRight
                        color: row.on ? pk.theme.fgWhite : pk.theme.fgDim
                        Behavior on color { ColorAnimation { duration: 140 } }
                        font.family: pk.theme.family; font.pixelSize: pk.wide ? 11 : 12
                        font.weight: row.on ? Font.Medium : Font.Normal
                    }
                    Text {
                        id: sub
                        visible: text !== ""
                        anchors.baseline: main.baseline
                        text: row.modelData.sub || ""
                        width: Math.max(0, Math.min(implicitWidth, parent.width - main.width - 14))
                        elide: Text.ElideRight
                        color: pk.rgba(pk.theme.fgDim, row.on ? 0.95 : 0.6)
                        font.family: pk.theme.family; font.pixelSize: 10; font.letterSpacing: 0.4
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: pk.sel = row.index        // real pointer motion only
                    onClicked: { pk.sel = row.index; pk.accept() }
                }
            }
        }
    }

    Component {
        id: gridComp
        Item {
        width: gv.width; height: gv.height
        // whole rows only: Contain keeps the scroll a multiple of the row height
        function positionViewAtIndex(i, mode) { gv.positionViewAtIndex(i, GridView.Contain) }
        GridView {
            id: gv
            readonly property real cw: view.picW + 20
            readonly property real ch: view.picH + 40
            width: view.cols * cw
            height: Math.min(Math.ceil(pk.shownItems.length / view.cols), 3) * ch
            cellWidth: cw; cellHeight: ch
            model: pk.shownItems
            currentIndex: pk.sel
            clip: true
            interactive: false
            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool on: index === pk.sel
                width: gv.cw; height: gv.ch
                opacity: on ? 1 : 0.5
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Image {
                    id: pic
                    x: 10; y: 6; width: view.picW; height: view.picH
                    source: cell.modelData.icon ? "file://" + cell.modelData.icon : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true; smooth: true
                    sourceSize.width: 432
                    scale: cell.on ? 1.04 : 1
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }
                Rectangle {                 // the chosen one: a line of accent light under it
                    anchors.horizontalCenter: pic.horizontalCenter
                    y: pic.y + pic.height + 7; width: pic.width * 0.7; height: 1
                    opacity: cell.on ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: pk.rgba(pk.theme.accent, 0) }
                        GradientStop { position: 0.5; color: pk.rgba(pk.theme.accent, 1) }
                        GradientStop { position: 1.0; color: pk.rgba(pk.theme.accent, 0) }
                    }
                    layer.enabled: true
                    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: pk.theme.accent; shadowBlur: 0.5; blurMax: 8 }
                }
                Row {                       // the label; the current one has a quiet dot
                    anchors.horizontalCenter: pic.horizontalCenter
                    y: pic.y + pic.height + 14
                    spacing: 7
                    Rectangle {
                        visible: !!cell.modelData.current
                        anchors.verticalCenter: parent.verticalCenter
                        width: 4; height: 4; radius: 2
                        color: pk.theme.fgBright
                    }
                    Text {
                        width: Math.min(implicitWidth, pic.width - 12); elide: Text.ElideRight
                        text: cell.modelData.text
                        color: cell.on ? pk.theme.fgWhite : pk.theme.fgDim
                        font.family: pk.theme.family; font.pixelSize: 11
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: pk.sel = cell.index
                    onClicked: { pk.sel = cell.index; pk.accept() }
                }
            }
        }
        // where more rows lie beyond the edge, the pictures sink into the fog there
        // (a picture is never faded whole: a 160px row faded by its top edge vanished)
        Rectangle {
            width: gv.width; height: 44
            opacity: gv.atYBeginning ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 200 } }
            gradient: Gradient {
                GradientStop { position: 0.0; color: pk.rgba(pk.theme.bgDark, 0.96) }
                GradientStop { position: 1.0; color: pk.rgba(pk.theme.bgDark, 0) }
            }
        }
        Rectangle {
            y: gv.height - height; width: gv.width; height: 44
            opacity: gv.atYEnd ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 200 } }
            gradient: Gradient {
                GradientStop { position: 0.0; color: pk.rgba(pk.theme.bgDark, 0) }
                GradientStop { position: 1.0; color: pk.rgba(pk.theme.bgDark, 0.96) }
            }
        }
        }
    }
}
