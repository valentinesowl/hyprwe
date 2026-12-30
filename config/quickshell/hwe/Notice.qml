// Notice.qml — a notification told by light (LANGUAGE.md §5 «Уведомления»).
// normal: light runs from the right end of the line to the centre (900ms) → the fog
//   condenses there (plateau ±180px, gone by ±450px) → the words surface from it
//   (blur → sharp, tracking 2.5 → 0.2) → hold 4.4s → dissolve → a bead slides to the
//   right end of the line and stays, dimming with age.
// low: light to the centre, it goes out, a bead. No fog, no words.
// One at a time from a queue (critical first, at once). Actions = words, the main one
// underlined by light. Left click on the words: the default action (else: seen); right
// click: seen — it goes at once and leaves no bead.
// Beads are what was MISSED: only a notice that timed out unanswered leaves one (not a
// transient one), and it stays alive with the sender (its actions still work) until it
// is answered, dismissed (right click on the bead) or withdrawn by the sender. All are
// kept: the newest 8 ride the line, the rest are a quiet "+N" — a click on it opens the
// whole list (BeadList). Pointing at a bead lights it and shows its gist in a small
// cloud below (BeadPeek — shows only, opens nothing). Left click on a bead: told again
// now — the one on screen steps aside (and becomes a bead itself), the replay skips the
// run of light.
// critical: the same fog as normal (no slab — the band, the date stay clear); the
//   urgency is light only: an `urgent` light runs in, and while unanswered the line
//   smoulders urgent on both sides of the words. Holds until acknowledged (click on
//   the band, or ack()). Words keep the text colour — urgent is light, never ink.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

Item {
    id: n
    required property var theme
    required property real lineX0
    required property real lineX1
    required property real lineY
    required property real bandH
    required property var host            // the field window: parent of the popups
    anchors.fill: parent

    readonly property real cx: width / 2
    property string app: ""
    property string title: ""
    property string body: ""
    property string level: "normal"
    readonly property bool low: level === "low"
    readonly property bool crit: level === "critical"
    readonly property bool waiting: crit && held     // critical, on screen, unanswered
    property bool held: false
    readonly property color lightColor: crit ? theme.urgent : theme.accent
    property real gap: 0      // half-width of the soft gap the band line opens for the words

    function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // ───────────────────────── the queue
    // One event at a time, told whole: a burst waits its turn (a shorter hold while
    // others wait); a critical one goes to the front. An item:
    //   { app, title, body, level, actions: [{ text, invoke() }], open(), done(answered) }
    //   — open/done/actions optional. Set here: _bead (its bead's key), _gone (withdrawn).
    property var queue: []
    property var cur: null                 // the item on screen
    property var curActions: []
    readonly property bool busy: cur !== null
    property bool fast: false              // a replay: no run of light, quicker words
    property bool quick: false             // leaving at once: answered, dismissed, stepped aside

    function post(it) {
        if (!it.at) it.at = Date.now();
        const q = queue.filter(x => x !== it);
        if (it.level === "critical") q.unshift(it); else q.push(it);
        queue = q;
        if (it.level === "critical") stepAside();       // critical comes first, now
        pump();
    }
    function pump() {
        if (busy || queue.length === 0) return;
        const q = queue.slice(); const it = q.shift(); queue = q;
        cur = it; answered = false;
        fast = it._bead !== undefined;
        app = it.app || ""; title = it.title || ""; body = it.body || "";
        level = fast && it.level === "low" ? "normal" : (it.level || "normal");   // a replay of a low one has words
        curActions = low ? [] : (it.actions || []);
        enter.restart();
    }
    // the one on screen goes now, unanswered (it becomes a bead, as on timeout);
    // a critical one is never pushed aside
    function stepAside() {
        if (!cur || crit || leave.running) return;
        quick = true;
        enter.stop(); hold.stop();
        leave.restart();
    }
    // the sender withdrew it: drop it from the queue and its bead, or let it go now
    function withdraw(it) {
        queue = queue.filter(x => x !== it);
        dropBead(it, "");
        if (cur === it) {
            it._gone = true;
            if (!leave.running) { quick = true; enter.stop(); hold.stop(); held = false; leave.restart() }
        }
    }
    property bool answered: false
    function ack() { if (waiting) { answered = true; held = false; quick = true; leave.restart() } }
    function dismiss() { act(() => {}) }                 // seen: goes now, no bead
    // Super+Enter: the underlined word — the main action, else a critical's OK, else
    // a plain notice is "seen" and goes now
    function answer() {
        if (!cur || leave.running) return;
        if (curActions.length > 0) act(curActions[0].invoke);
        else if (waiting) ack();
        else dismiss();
    }
    // an act on the words: run it and let the notice go (it has been answered)
    function act(fn) {
        if (!cur || leave.running) return;
        try { fn() } catch (e) {}
        answered = true; quick = true;
        enter.stop(); hold.stop(); held = false;
        leave.restart();
    }
    function finish() {
        const it = cur, ans = answered;
        cur = null; answered = false; quick = false;
        if (it && !it._gone) {
            if (ans) { dropBead(it, ""); release(it, true) }        // answered: gone for good
            else if (it.transient) release(it, false);              // not to be kept: expired
            else if (it._bead === undefined) addBead(it);           // missed: a bead
        }
        Qt.callLater(pump);
    }
    // tell the sender: dismissed (answered) or expired
    function release(it, answered) { if (it.done) { try { it.done(answered) } catch (e) {} } }

    // ───────────────────────── beads: the missed ones, alive with the sender
    property int beadSeq: 0
    property var beadItems: ({})
    readonly property int shownMax: 8                  // on the line; the rest are "+N"
    readonly property int hidden: Math.max(0, beads.count - shownMax)
    function addBead(it) {
        if (!it.at) it.at = Date.now();
        it._bead = ++beadSeq;
        beadItems[it._bead] = it;
        beads.append({ key: it._bead, urgent: it.level === "critical" });
    }
    function stash(it) { if (!it.transient) addBead(it) }
    function info(key) { return beadItems[key] ?? null }
    function clearAll() { for (let i = beads.count - 1; i >= 0; i--) removeBead(i, "dismiss") }
    // newest first, for the list
    readonly property var keysNewest: {
        const a = [];
        for (let i = beads.count - 1; i >= 0; i--) a.push(beads.get(i).key);
        return a;
    }
    // how long ago, tersely (ticks while a peek or the list is open)
    property real now: Date.now()
    Timer { interval: 20000; repeat: true; running: peek.visible || beadList.visible; onTriggered: n.now = Date.now() }
    function ago(t) {
        const m = Math.floor((now - t) / 60000);
        return m < 1 ? "now" : m < 60 ? m + "m" : Math.floor(m / 60) + "h" + (m % 60 ? " " + (m % 60) + "m" : "");
    }
    function beadAt(key) { for (let i = 0; i < beads.count; i++) if (beads.get(i).key === key) return i; return -1 }
    // how: "dismiss" | "expire" | "" (the sender already closed it)
    function removeBead(i, how) {
        const key = beads.get(i).key, it = beadItems[key];
        beads.remove(i);
        delete beadItems[key];
        if (!it) return;
        delete it._bead;
        if (how) release(it, how === "dismiss");
    }
    function dropBead(it, how) {
        if (it._bead === undefined) return;
        const i = beadAt(it._bead);
        if (i >= 0) removeBead(i, how);
    }
    function replay(key) {                    // left click on a bead: told again, now
        const it = beadItems[key];
        if (!it || cur === it) return;
        queue = [it].concat(queue.filter(x => x !== it));
        if (cur) stepAside(); else pump();
    }
    function forget(key) {                    // right click on a bead: dismissed
        const it = beadItems[key];
        if (!it) return;
        if (cur === it) dismiss(); else removeBead(beadAt(key), "dismiss");
    }

    // ───────────────────────── fog that condenses under the words (cloud.frag)
    // An ellipse, not a box: dense to ±180px, gone by ±450px sideways; ~70px downward.
    ShaderEffect {
        id: fog
        opacity: 0
        x: n.cx - 450; y: n.lineY - 70
        width: 900; height: 140
        property vector2d sizev: Qt.vector2d(width, height)
        property vector2d centerv: Qt.vector2d(450, 70)
        property vector2d radiiv: Qt.vector2d(450, 70)
        property color tone: n.theme.bgDark
        property real plateau: 0.4
        property real strength: 0.9      // §5: 90% under the words (the old "brick" was the box shape)
        fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
    }

    // ───────────────────────── the light: a dot with a fading trail
    Item {
        id: light
        x: n.lineX1; y: n.lineY
        opacity: 0
        Rectangle {                       // trail, behind the dot (to its right)
            id: trail
            x: 0; y: -0.5; height: 1
            width: 0
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: n.rgba(n.lightColor, 0.9) }
                GradientStop { position: 1.0; color: n.rgba(n.lightColor, 0.0) }
            }
        }
        Rectangle {                       // glow
            x: -9; y: -9; width: 18; height: 18; radius: 9
            color: n.rgba(n.lightColor, 0.45)
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 16 }
        }
        Rectangle {                       // core
            x: -2.5; y: -2.5; width: 5; height: 5; radius: 2.5
            color: Qt.tint(n.lightColor, Qt.rgba(1, 1, 1, 0.4))     // core: light, whitened
        }
    }

    // ───────────────────────── critical, unanswered: the line smoulders on both sides
    Item {
        id: smoulder
        anchors.fill: parent
        opacity: n.waiting ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 700 } }
        property real glow: 0.55
        SequentialAnimation on glow {
            running: n.waiting
            loops: Animation.Infinite
            NumberAnimation { to: 1.0; duration: 1200; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.55; duration: 1200; easing.type: Easing.InOutSine }
        }
        Repeater {
            model: [-1, 1]
            Rectangle {
                required property int modelData
                readonly property real inner: words.width / 2 + 18
                readonly property real len: 300
                x: modelData < 0 ? n.cx - inner - len : n.cx + inner
                y: n.lineY - 0.5
                width: len; height: 1
                opacity: smoulder.glow
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    // dissolves at both ends: ~45px in from the words, long tail outward
                    GradientStop { position: 0.0;  color: n.rgba(n.theme.urgent, 0) }
                    GradientStop { position: modelData < 0 ? 0.85 : 0.15; color: n.rgba(n.theme.urgent, 0.95) }
                    GradientStop { position: 1.0;  color: n.rgba(n.theme.urgent, 0) }
                }
                layer.enabled: true
                layer.effect: MultiEffect { shadowEnabled: true; shadowColor: n.theme.urgent; shadowBlur: 0.6; blurMax: 10 }
            }
        }
    }

    // ───────────────────────── the words
    // left click on the words: what the notice is about (its default action), else seen;
    // right click: seen. Below the action words, above the band's ack area.
    MouseArea {
        x: words.x - 10; y: 0; width: words.width + 20; height: n.bandH
        z: 1
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        enabled: words.opacity > 0.5 && !!n.cur && !leave.running
        visible: enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: (m) => {
            if (m.button === Qt.LeftButton && n.cur.open) n.act(() => n.cur.open());
            else if (n.waiting) n.ack();
            else n.dismiss();
        }
    }
    Row {
        id: words
        z: 2
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0; height: n.bandH
        spacing: 14
        opacity: 0
        property real track: 2.5
        property real blurv: 1
        // no layer here: a layered blur on the words painted a box over the band while it
        // animated (the line vanished around the words, then snapped to hard edges)
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: n.app
            textFormat: Text.PlainText
            width: Math.min(implicitWidth, 200); elide: Text.ElideRight
            color: ac.lifted ? n.theme.fgWhite : n.theme.fgDim
            font: n.theme.headingFont(0.6, 1.5, words.track)
            Cond { id: ac; kind: "dim"; surface: "note" }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: n.title
            width: Math.min(implicitWidth, 360); elide: Text.ElideRight
            color: n.theme.fgWhite
            Cond { kind: "txt"; surface: "note" }
            font.family: n.theme.family; font.pixelSize: 12; font.weight: Font.Medium
            font.letterSpacing: words.track
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: n.body !== ""
            text: n.body
            width: Math.min(implicitWidth, 480); elide: Text.ElideRight
            color: bc.lifted ? n.theme.fgWhite : n.theme.fgDim
            Cond { id: bc; kind: "dim"; surface: "note" }
            font.family: n.theme.family; font.pixelSize: 11; font.letterSpacing: words.track
        }
        Repeater {                        // actions: words in the text colour; the first one
            model: n.curActions           // (the main one) underlined by a line of light
            Text {
                id: actWord
                required property var modelData
                required property int index
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.text
                color: n.theme.fgWhite
                Cond { kind: "txt"; surface: "note" }
                font.family: n.theme.family; font.pixelSize: 10; font.letterSpacing: words.track + 1.5
                Rectangle {
                    visible: actWord.index === 0
                    anchors.top: parent.bottom; anchors.topMargin: 2
                    x: -4; width: parent.width + 8; height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: n.rgba(n.theme.accent, 0) }
                        GradientStop { position: 0.3; color: n.rgba(n.theme.accent, 1) }
                        GradientStop { position: 0.7; color: n.rgba(n.theme.accent, 1) }
                        GradientStop { position: 1.0; color: n.rgba(n.theme.accent, 0) }
                    }
                    layer.enabled: true
                    layer.effect: MultiEffect { shadowEnabled: true; shadowColor: n.theme.accent; shadowBlur: 0.5; blurMax: 8 }
                }
                MouseArea {
                    anchors.fill: parent; anchors.margins: -5
                    enabled: words.opacity > 0.5
                    cursorShape: Qt.PointingHandCursor
                    onClicked: n.act(() => actWord.modelData.invoke())
                }
            }
        }
        Text {                            // critical: the one way out, underlined by light
            anchors.verticalCenter: parent.verticalCenter
            visible: n.crit
            text: "OK"
            color: n.theme.fgWhite
            Cond { kind: "txt"; surface: "note" }
            font.family: n.theme.family; font.pixelSize: 10; font.letterSpacing: words.track + 1.5
            Rectangle {
                visible: n.curActions.length === 0   // one main act: an action, if any, else OK
                anchors.top: parent.bottom; anchors.topMargin: 2
                x: -4; width: parent.width + 8; height: 1
                gradient: Gradient {             // the underline dissolves at its ends too
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0;  color: n.rgba(n.theme.urgent, 0) }
                    GradientStop { position: 0.3;  color: n.rgba(n.theme.urgent, 1) }
                    GradientStop { position: 0.7;  color: n.rgba(n.theme.urgent, 1) }
                    GradientStop { position: 1.0;  color: n.rgba(n.theme.urgent, 0) }
                }
                layer.enabled: true
                layer.effect: MultiEffect { shadowEnabled: true; shadowColor: n.theme.urgent; shadowBlur: 0.5; blurMax: 8 }
            }
        }
    }

    // a critical notice waits for an answer: a click anywhere on the band
    MouseArea {
        x: 0; y: 0; width: n.width; height: n.bandH
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        enabled: n.waiting
        visible: n.waiting
        cursorShape: Qt.PointingHandCursor
        onClicked: n.ack()
    }

    // ───────────────────────── beads: traces of past events at the right end
    ListModel { id: beads }
    Repeater {
        model: beads
        Item {
            id: bead
            required property int index
            required property bool urgent
            required property int key
            readonly property int age: beads.count - 1 - index           // 0 = newest
            readonly property bool lit: n.hoverKey === key
            visible: age < n.shownMax
            width: 4; height: 4
            // its own flight from the centre (so the next notice need not wait for it)
            readonly property real slot: n.lineX1 - 6 - age * 9 - 2
            property real home: slot
            Behavior on home { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
            property real fly: 1
            NumberAnimation on fly { from: 1; to: 0; duration: 900; easing.type: Easing.InOutCubic }
            x: home + fly * (n.cx - 2 - home)
            y: n.lineY - 2
            readonly property color tint: urgent ? n.theme.urgent : n.theme.fgBright
            Rectangle {                       // pointed at: a soft glow around it
                anchors.centerIn: parent
                width: 14; height: 14; radius: 7
                color: n.rgba(bead.urgent ? n.theme.urgent : n.theme.accent, 0.5)
                opacity: bead.lit ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 180 } }
                layer.enabled: true
                layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 12 }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 4; height: 4; radius: 2
                scale: bead.lit ? 1.5 : 1
                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                color: bead.lit ? Qt.tint(bead.tint, Qt.rgba(1, 1, 1, 0.5)) : bead.tint
                opacity: bead.lit ? 1 : 0.55 * Math.pow(0.8, bead.age)
                Behavior on opacity { NumberAnimation { duration: 180 } }
            }
            // left click → told again now; right click → dismissed; pointing → its gist
            MouseArea {
                x: -2.5; width: 9; y: -(n.lineY - 2); height: n.bandH
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: {
                    if (containsMouse) { n.hoverX = bead.home + 2; n.hoverKey = bead.key }   // x first: the key wakes the peek
                    else if (n.hoverKey === bead.key) n.hoverKey = -1;
                }
                onClicked: (m) => { n.hoverKey = -1; m.button === Qt.RightButton ? n.forget(bead.key) : n.replay(bead.key) }
            }
        }
    }
    property int hoverKey: -1
    property real hoverX: 0

    // the rest, beyond the newest 8: a quiet count; a click opens them all
    Text {
        id: more
        readonly property real shown: n.hidden > 0 ? 1 : 0
        opacity: shown
        Behavior on opacity { NumberAnimation { duration: 400 } }
        visible: opacity > 0
        text: "+" + Math.max(1, n.hidden)
        x: n.lineX1 - 6 - n.shownMax * 9 - 8 - width
        y: n.lineY - height / 2
        color: moreArea.containsMouse || beadList.visible ? n.theme.fgWhite : n.theme.fgDim
        Behavior on color { ColorAnimation { duration: 160 } }
        font.family: n.theme.family; font.pixelSize: 9; font.letterSpacing: 1
        MouseArea {
            id: moreArea
            x: -6; width: parent.width + 12; y: -(n.lineY - parent.height / 2); height: n.bandH
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: beadList.toggle(n.lineX1 + 4)
        }
    }
    readonly property real moreX0: more.x
    readonly property real moreX1: more.x + more.width
    readonly property real moreShown: more.opacity

    BeadPeek { id: peek; notice: n; theme: n.theme; host: n.host; bandH: n.bandH }
    BeadList { id: beadList; notice: n; theme: n.theme; host: n.host; bandH: n.bandH }

    // ───────────────────────── arrival: light → fog → words
    SequentialAnimation {
        id: enter
        ScriptAction { script: { light.x = n.lineX1; trail.width = 0; light.opacity = n.fast ? 0 : 1; words.track = 2.5; words.blurv = 1 } }
        ParallelAnimation {               // a replay skips the run (durations 0)
            NumberAnimation { target: light; property: "x"; to: n.cx; duration: n.fast ? 0 : 900; easing.type: Easing.InOutCubic }
            SequentialAnimation {
                NumberAnimation { target: trail; property: "width"; to: 170; duration: n.fast ? 0 : 450; easing.type: Easing.OutCubic }
                NumberAnimation { target: trail; property: "width"; to: 0; duration: n.fast ? 0 : 450; easing.type: Easing.InCubic }
            }
        }
        ParallelAnimation {
            NumberAnimation { target: light; property: "opacity"; to: 0; duration: n.fast ? 0 : 450 }
            NumberAnimation { target: fog; property: "opacity"; to: n.low ? 0 : 1; duration: n.fast ? 350 : 700; easing.type: Easing.OutCubic }
        }
        ParallelAnimation {
            NumberAnimation { target: words; property: "opacity"; to: n.low ? 0 : 1; duration: n.fast ? 400 : 700 }
            NumberAnimation { target: words; property: "blurv"; to: 0; duration: n.fast ? 450 : 900; easing.type: Easing.OutCubic }
            NumberAnimation { target: words; property: "track"; to: 0.2; duration: n.fast ? 500 : 1100; easing.type: Easing.OutCubic }
            NumberAnimation { target: n; property: "gap"; to: n.low ? 0 : words.width / 2 + 18; duration: n.fast ? 450 : 900; easing.type: Easing.OutCubic }
        }
        ScriptAction {
            script: {
                if (n.low) leave.restart();
                else if (n.crit) n.held = true;   // waits for ack()
                else {
                    // others waiting: shorter; something to answer: longer
                    hold.interval = n.queue.length > 0 ? 2500 : n.curActions.length > 0 ? 8000 : 4400;
                    hold.restart();
                }
            }
        }
    }
    Timer { id: hold; interval: 4400; onTriggered: leave.restart() }

    // ───────────────────────── departure: words dissolve (→ a bead flies off on its own)
    // quick: answered / dismissed / stepped aside — the next one comes almost at once
    SequentialAnimation {
        id: leave
        ParallelAnimation {
            NumberAnimation { target: light; property: "opacity"; to: 0; duration: 200 }
            NumberAnimation { target: words; property: "opacity"; to: 0; duration: n.quick ? 260 : 700 }
            NumberAnimation { target: words; property: "blurv"; to: 1; duration: n.quick ? 260 : 700 }
            NumberAnimation { target: words; property: "track"; to: 1.5; duration: n.quick ? 260 : 700; easing.type: Easing.InCubic }
            NumberAnimation { target: fog; property: "opacity"; to: 0; duration: n.quick ? 340 : 900; easing.type: Easing.InOutQuad }
            NumberAnimation { target: n; property: "gap"; to: 0; duration: n.quick ? 340 : 900; easing.type: Easing.InOutQuad }
        }
        ScriptAction { script: n.finish() }
    }
}
