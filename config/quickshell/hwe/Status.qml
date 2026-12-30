// Status.qml — network, VPN, Bluetooth, sound, brightness, updates, battery in the band (LANGUAGE.md §5).
// Icons live in the fog: fg_dim, quiet; each is an entry point with an explicit act
// (never hover, §2.7):
//   network, VPN — click: the NetworkManager menu (nm-applet's, under the icon);
//                  fallback nmtui in a terminal
//   Bluetooth    — only with an adapter; clear ink while a device is connected.
//                  Click: its menu (FogMenu list): on/off, known devices (click:
//                  connect / disconnect, battery), "Find new devices" (click one to
//                  pair; it connects once paired), "Forget a device", Blueman for the
//                  rest. A device paired without a saved key (Blueman's Connect does
//                  that) links but BlueZ drops its input: it says "pair again". Codes
//                  are asked by blueman-applet's agent (it stays in the tray).
//   sound        — click: mixer (output devices), right-click: mute, scroll: volume ±5%
//   brightness   — scroll: ±5% (both wheels surface the right edge via Levels.touched)
//   moon         — click: night light on/off (hwe sunset); accent while on
// Numbers appear only when they matter (battery < 30%).
// Some icons exist only while something happens: the microphone while an application
// captures audio (a privacy signal — shown in the text colour, not dim), and screen
// recording while wf-recorder runs (an urgent dot, smouldering; click stops it).
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.SystemTray

Row {
    id: st
    required property var theme
    required property var fogMenu         // FogMenu: menus in the fog, above windows
    required property var levels          // Levels: sound / light / mic (shared with the edge)
    spacing: 9
    height: parent.height

    readonly property string iconFamily: theme.font.icon_family ?? "Symbols Nerd Font Mono"

    // ───────────────────────── network
    readonly property var netDev: {
        let best = null;
        for (const d of Networking.devices.values) {
            if (!d.connected) continue;
            if (d.type === DeviceType.Wifi) return d;   // wifi first: it has a strength
            if (d.type === DeviceType.Wired) best = d;
        }
        return best;
    }
    readonly property real signal: {
        const d = netDev;
        if (!d || d.type !== DeviceType.Wifi) return -1;
        for (const n of d.networks.values) if (n.connected) return n.signalStrength;
        return -1;
    }
    readonly property string netGlyph: {
        if (!netDev) return "\u{f092e}";                       // wifi off
        if (netDev.type === DeviceType.Wired) return "\u{f0200}";
        const s = signal > 1 ? signal / 100 : signal;           // 0..1 either way
        return s >= 0.75 ? "\u{f0928}" : s >= 0.5 ? "\u{f0925}" : s >= 0.25 ? "\u{f0922}" : "\u{f091f}";
    }

    function nmMenu(icon) {
        for (const it of SystemTray.items.values) {
            if (it.id.indexOf("nm-applet") >= 0 && it.hasMenu) {
                st.fogMenu.openAt(it.menu, icon.mapToItem(null, icon.width, 0).x);
                return;
            }
        }
        Quickshell.execDetached(["kitty", "-e", "nmtui"]);
    }

    // ───────────────────────── Bluetooth (BlueZ through Quickshell.Bluetooth)
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property bool btOn: !!bt && bt.enabled
    readonly property int btLinked: !btOn ? 0 : bt.devices.values.filter(d => d.connected).length
    property bool btScanStarted: false     // our search: it stops when the menu closes
    property var btWantLink: ({})          // address → connect as soon as it is paired
    property bool btForgetting: false      // a click on a known device forgets it
    function btSearch() { st.btScanStarted = true; st.bt.discovering = true }
    function btName(d) { return d.name || d.deviceName || d.address }
    function btBare(d) { return /^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i.test(st.btName(d)) }   // no name yet
    function btItems() {
        const a = st.bt;
        if (!a) return [];
        const out = [{ text: "Bluetooth", marked: a.enabled, keep: true, act: () => { a.enabled = !a.enabled } }];
        if (a.enabled) {
            const devs = a.devices.values;
            const byName = (x, y) => (y.connected - x.connected) || st.btName(x).localeCompare(st.btName(y));
            const known = devs.filter(d => d.paired || d.bonded).sort(byName);
            if (known.length) out.push({ separator: true });
            for (const d of known) {
                if (st.btForgetting || !d.bonded) {
                    const again = !st.btForgetting;
                    out.push({ text: st.btName(d) + (again ? "  ·  pair again" : "  ·  forget"), marked: d.connected, keep: true,
                               act: () => { st.btForgetting = false; d.forget(); if (again) st.btSearch() } });
                    continue;
                }
                const how = d.state === BluetoothDeviceState.Connecting ? "connecting"
                          : d.state === BluetoothDeviceState.Disconnecting ? "disconnecting"
                          : d.connected && d.batteryAvailable ? Math.round(d.battery > 1 ? d.battery : d.battery * 100) + "%" : "";
                out.push({ text: st.btName(d) + (how ? "  ·  " + how : ""), marked: d.connected, keep: true,
                           act: () => { if (d.connected) d.disconnect(); else d.connect() } });
            }
            if (known.length) out.push({ text: st.btForgetting ? "Keep them all" : "Forget a device", keep: true,
                                         act: () => { st.btForgetting = !st.btForgetting } });
            out.push({ separator: true });
            if (a.discovering) {
                out.push({ text: "Searching  ·  stop", keep: true, act: () => { a.discovering = false } });
                for (const d of devs.filter(d => !d.paired && !d.bonded && !st.btBare(d)).sort(byName))
                    out.push({ text: st.btName(d) + (d.pairing ? "  ·  pairing" : "  +"), keep: true,
                               act: () => { const w = Object.assign({}, st.btWantLink); w[d.address] = true;
                                            st.btWantLink = w; d.trusted = true; d.pair() } });
            } else {
                out.push({ text: "Find new devices", keep: true,
                           act: () => st.btSearch() });
            }
        }
        out.push({ separator: true });
        out.push({ text: "Blueman", act: () => Quickshell.execDetached(["blueman-manager"]) });
        return out;
    }
    function btMenu(icon) {
        st.fogMenu.openList(st.btItems, icon.mapToItem(null, icon.width, 0).x, () => {
            if (st.btScanStarted && st.bt) st.bt.discovering = false;
            st.btScanStarted = false;
            st.btForgetting = false;
        });
    }
    // a device paired from the menu connects at once
    Instantiator {
        model: Bluetooth.devices
        delegate: Connections {
            required property var modelData
            target: modelData
            function onPairedChanged() {
                if (!modelData.paired || !st.btWantLink[modelData.address]) return;
                const w = Object.assign({}, st.btWantLink); delete w[modelData.address]; st.btWantLink = w;
                modelData.connect();
            }
        }
    }

    // ───────────────────────── VPN (NetworkManager: wireguard + vpn connections)
    property bool hasVpn: false
    property bool vpnUp: false
    Process {
        id: vpnProbe
        command: ["nmcli", "-t", "-f", "TYPE,ACTIVE", "con", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                let any = false, up = false;
                for (const l of text.split("\n")) {
                    const m = l.match(/^(wireguard|vpn):(yes|no)$/);
                    if (!m) continue;
                    any = true; if (m[2] === "yes") up = true;
                }
                st.hasVpn = any; st.vpnUp = up;
            }
        }
    }
    Timer { interval: 3000; running: true; repeat: true; triggeredOnStart: true; onTriggered: vpnProbe.running = true }

    // ───────────────────────── brightness (Levels: the shared source with the edge surface)
    readonly property real bright: levels.bright
    readonly property string brightGlyph: bright < 0.34 ? "\u{f00de}" : bright < 0.67 ? "\u{f00df}" : "\u{f00e0}"

    // ───────────────────────── night light (hwe sunset: blue filtered by time of day)
    property string sunset: ""                 // "on" / "off"; "" = unknown → no moon
    Process {
        id: sunsetProbe
        command: ["hwe", "sunset", "status"]
        stdout: StdioCollector { onStreamFinished: st.sunset = text.trim() }
    }
    Process {
        id: sunsetToggle
        command: ["hwe", "sunset"]
        onExited: sunsetProbe.running = true
    }
    Timer { interval: 10000; running: true; repeat: true; triggeredOnStart: true; onTriggered: sunsetProbe.running = true }

    // ───────────────────────── microphone in use (capture streams in PipeWire)
    PwObjectTracker { objects: Pipewire.nodes.values.filter(n => n.isStream) }
    readonly property bool micBusy: Pipewire.nodes.values.some(n =>
        n.isStream && (n.properties["media.class"] ?? "") === "Stream/Input/Audio")

    // ───────────────────────── screen recording (wf-recorder, as `hwe record` runs it)
    property bool recording: false
    Process {
        id: recProbe
        command: ["pgrep", "-x", "wf-recorder"]
        onExited: (code) => st.recording = code === 0
    }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: recProbe.running = true }

    // ───────────────────────── package updates (updates.py: an hourly check, cached; a
    // poll also notices the package database changing right after an upgrade)
    property int updates: 0
    Process {
        id: updProbe
        command: ["python3", "-I", Quickshell.shellDir + "/updates.py"]
        stdout: StdioCollector {
            onStreamFinished: { try { st.updates = JSON.parse(text).count ?? 0 } catch (e) {} }
        }
    }
    Timer { interval: 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: updProbe.running = true }

    // ───────────────────────── sound
    readonly property real vol: levels.vol
    readonly property bool muted: levels.muted
    readonly property string volGlyph: muted || vol <= 0.001 ? "\u{f075f}"
        : vol < 0.34 ? "\u{f057f}" : vol < 0.67 ? "\u{f0580}" : "\u{f057e}"

    // ───────────────────────── battery
    readonly property var bat: UPower.displayDevice
    readonly property bool hasBat: bat && bat.isLaptopBattery !== undefined && bat.isPresent
    readonly property real pct: !bat ? 0 : (bat.percentage > 1 ? bat.percentage / 100 : bat.percentage)
    readonly property bool charging: bat && bat.state === UPowerDeviceState.Charging   // full on AC = a full battery
    readonly property string batGlyph: {
        if (charging) return "\u{f0084}";
        const steps = ["\u{f008e}", "\u{f007a}", "\u{f007b}", "\u{f007c}", "\u{f007d}",
                       "\u{f007e}", "\u{f007f}", "\u{f0080}", "\u{f0081}", "\u{f0082}", "\u{f0079}"];
        return steps[Math.max(0, Math.min(10, Math.round(pct * 10)))];
    }

    component Glyph: Text {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        color: glyphCond.lifted ? st.theme.fgWhite : st.theme.fgDim      // §6: fog, or clear ink
        font.family: st.iconFamily
        font.pixelSize: 11
        Cond { id: glyphCond; kind: "dim" }
        readonly property bool lifted: glyphCond.lifted   // for icons that set their own colour
    }

    Glyph {
        visible: st.recording
        text: "\u{f044a}"
        color: st.theme.urgent
        font.pixelSize: 9
        SequentialAnimation on opacity {
            running: st.recording; loops: Animation.Infinite
            NumberAnimation { to: 0.45; duration: 1200; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0; duration: 1200; easing.type: Easing.InOutSine }
        }
        MouseArea {
            anchors.fill: parent; anchors.margins: -5
            cursorShape: Qt.PointingHandCursor
            onClicked: { Quickshell.execDetached(["hwe", "record"]); recProbe.running = true }
        }
    }

    Glyph {
        visible: st.micBusy
        text: "\u{f036c}"
        color: st.theme.fgWhite
    }

    Glyph {
        id: netIcon
        text: st.netGlyph
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: st.nmMenu(netIcon)
        }
    }

    Glyph {
        id: vpnIcon
        visible: st.hasVpn
        text: st.vpnUp ? "\u{f099d}" : "\u{f099e}"      // shield-lock / shield-off
        opacity: st.vpnUp ? 1 : 0.55
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: st.nmMenu(vpnIcon)
        }
    }

    Glyph {
        id: btIcon
        visible: !!st.bt
        text: !st.btOn ? "\u{f00b2}" : st.btLinked > 0 ? "\u{f00b1}" : "\u{f00af}"   // off / linked / on
        color: st.btLinked > 0 || lifted ? st.theme.fgWhite : st.theme.fgDim
        opacity: st.btOn ? 1 : 0.55
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: st.btMenu(btIcon)
        }
    }

    Glyph {
        id: volIcon
        text: st.volGlyph
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (m) => {
                if (m.button === Qt.LeftButton) Quickshell.execDetached(["pavucontrol", "--tab=3"])
                else if (m.button === Qt.RightButton) st.levels.toggleMute("vol")
            }
            onWheel: (w) => st.levels.step("vol", w.angleDelta.y > 0 ? 0.05 : -0.05)
        }
    }

    Glyph {
        visible: st.bright >= 0
        text: st.brightGlyph
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            acceptedButtons: Qt.NoButton
            onWheel: (w) => st.levels.step("light", w.angleDelta.y > 0 ? 0.05 : -0.05)
        }
    }

    // night light: the moon — accent while it filters blue, dim when off; click toggles
    Glyph {
        id: moonIcon
        visible: st.sunset !== ""
        text: "\u{f0594}"
        color: st.sunset === "on" ? st.theme.accent : lifted ? st.theme.fgWhite : st.theme.fgDim
        Behavior on color { ColorAnimation { duration: 400 } }
        MouseArea {
            anchors.fill: parent; anchors.margins: -4
            cursorShape: Qt.PointingHandCursor
            onClicked: sunsetToggle.running = true
        }
    }

    // package updates waiting: the glyph and their count, only while there are any
    Row {
        visible: st.updates > 0
        spacing: 4
        anchors.verticalCenter: parent.verticalCenter
        Glyph { text: "\u{f0baf}" }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: st.updates
            color: uc.lifted ? st.theme.fgWhite : st.theme.fgDim
            font.family: st.theme.family; font.pixelSize: 10; font.letterSpacing: 1.5
            Cond { id: uc; kind: "dim" }
        }
    }

    Row {
        visible: st.hasBat
        spacing: 4
        anchors.verticalCenter: parent.verticalCenter
        Glyph { text: st.batGlyph }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !st.charging && st.pct < 0.3
            text: Math.round(st.pct * 100)
            color: pc.lifted ? st.theme.fgWhite : st.theme.fgDim
            font.family: st.theme.family; font.pixelSize: 10; font.letterSpacing: 1.5
            Cond { id: pc; kind: "dim" }
        }
    }
}
