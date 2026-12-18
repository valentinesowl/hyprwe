// FogMenu.qml — an application menu (tray, NetworkManager) in the fog language; or a
// list the shell makes itself (Bluetooth): openList(fn, x, whenClosed), fn() → entries
// { text, marked, enabled, separator, keep, act } — re-read live while open; `keep`:
// the menu stays open after the act (to watch a device connect).
// Not a box: the entries are words surfacing from a dark haze under the band,
// right-aligned to the icon that opened them; they always open downward-left (no flip).
// Submenus replace the list in place, with "‹" to go back. Checked / selected = a
// small dot of accent light; separators = a short line dissolving at both ends;
// disabled = paler. Hover only brightens a word (it opens nothing); acts are clicks.
//
// Mechanics: a real xdg_popup (PopupWindow + grabFocus) on the clicked window — the
// compositor owns the grab: pointer and wheel go to the menu, a click elsewhere
// dismisses it. (Hand-made grabs on layer surfaces — Hyprland focus grab, a click-away
// catcher layer — lost the wheel and closed submenus on their own.) Esc closes too.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

PopupWindow {
    id: mw
    required property var theme
    required property var host           // the window the click lands on (anchor parent)
    required property int bandH

    property var root: null              // QsMenuHandle of the open menu, null = closed
    property var custom: null            // or a function → the shell's own entries
    property var whenClosed: null          // called once when a custom list closes
    readonly property bool open: root !== null || custom !== null
    property var stack: []               // submenu path, by entry TEXT (not object)
    property real anchorRight: 0         // x (in host) of the opener icon's right edge
    readonly property real pad: 70       // room for the haze around the words

    function openAt(handle, rightX) {
        if (root === handle && visible) { close(); return }       // the same icon again: close
        close();
        ready = false; shown = false; stack = []; anchorRight = rightX; root = handle;
        settle.restart();
    }
    function openList(fn, rightX, closed) {
        if (custom === fn && visible) { close(); return }
        close();
        ready = false; shown = false; stack = []; anchorRight = rightX; custom = fn; whenClosed = closed || null;
        settle.restart();
    }
    function close() {
        const cb = whenClosed;
        root = null; custom = null; whenClosed = null; stack = []; ready = false; shown = false;
        if (cb) { try { cb() } catch (e) {} }
    }
    // the shell's own entries, shaped like DBus menu entries for the same delegates
    function shaped(list) {
        return list.map(x => ({ text: x.text || "", enabled: x.enabled !== false, isSeparator: !!x.separator,
                                hasChildren: false, buttonType: x.marked === undefined ? 0 : 1,
                                checkState: x.marked ? Qt.Checked : Qt.Unchecked, keep: !!x.keep,
                                triggered: x.act || (() => {}) }));
    }

    // DBus menus arrive in pieces: show once the entries stop changing (one appearance,
    // already at its final size)
    property bool ready: false
    property bool shown: false
    Timer { id: settle; interval: 90; onTriggered: { mw.ready = true; mw.shown = true } }
    Connections {
        target: mw.custom ? null : mw.entries
        function onValuesChanged() { if (mw.root !== null && !mw.ready) settle.restart() }
    }
    onStackChanged: if (root !== null) { ready = false; settle.restart() }

    // the compositor dismissed the popup (a click elsewhere): forget the menu
    onVisibleChanged: if (!visible && open && shown) close()

    visible: open && shown
    grabFocus: true
    // input only where the words are: a click on the empty margin of the fixed-size
    // surface counts as a click elsewhere (dismisses)
    mask: Region { item: flick }
    color: "transparent"
    anchor.window: host
    anchor.rect.x: anchorRight + pad     // the popup's top-right corner, haze included
    anchor.rect.y: bandH
    anchor.rect.width: 1
    anchor.rect.height: 1
    anchor.edges: Edges.Bottom | Edges.Left
    anchor.gravity: Edges.Bottom | Edges.Left   // grow down and to the left
    anchor.adjustment: PopupAdjustment.Slide    // keep on screen by sliding, never flipping

    // long menus scroll: at most ~20 entries tall; words fade at an edge only where the
    // list continues (no hard cut)
    readonly property real maxListH: 440
    readonly property real listH: Math.min(list.implicitHeight, maxListH)
    // the surface NEVER resizes: a popup cannot simply grow — Qt recreates it, and a
    // grabbing popup cannot be recreated without a fresh click, so it vanished on entering
    // a submenu. Fixed at the maximum; words and haze adapt inside.
    readonly property real maxListW: 280
    implicitWidth: maxListW + 2 * pad
    implicitHeight: maxListH + pad + 20

    // The path is kept by entry text and re-resolved against the CURRENT entries: apps
    // rebuild their menus while open (nm-applet refreshes the network list), which replaces
    // the entry objects — a held object went stale and its submenu came up empty.
    // The root stays referenced throughout. Depth up to 2 (enough for tray/NM menus).
    function find(model, text) {
        if (!model || text === undefined) return null;
        for (const e of model.values) if (e.text === text && e.hasChildren) return e;
        return null;
    }
    QsMenuOpener { id: rootOpener; menu: mw.custom ? null : mw.root }
    QsMenuOpener { id: sub1; menu: mw.stack.length >= 1 ? mw.find(rootOpener.children, mw.stack[0]) : null }
    QsMenuOpener { id: sub2; menu: mw.stack.length >= 2 ? mw.find(sub1.children, mw.stack[1]) : null }
    readonly property var entries: custom ? shaped(custom())
                                 : stack.length >= 2 ? sub2.children
                                 : stack.length === 1 ? sub1.children : rootOpener.children

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: mw.close()

        // the wheel: caught by a MouseArea (the band's volume icon receives wheels this way;
        // Flickable / WheelHandler here never saw one). NoButton: clicks pass to the words.
        MouseArea {
            anchors.fill: parent
            z: 10
            acceptedButtons: Qt.NoButton
            onWheel: (e) => {
                const dy = e.pixelDelta.y !== 0 ? e.pixelDelta.y : e.angleDelta.y / 120 * 44;
                flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY - dy));
            }
        }

        // the haze behind the words (cloud.frag: elliptical, no edge)
        ShaderEffect {
            anchors.fill: parent
            property vector2d sizev: Qt.vector2d(width, height)
            property vector2d centerv: Qt.vector2d(width - mw.pad - list.width / 2, 12 + mw.listH / 2)
            property vector2d radiiv: Qt.vector2d(list.width / 2 + mw.pad, mw.listH / 2 + mw.pad * 0.6)
            property color tone: mw.theme.bgDark
            property real plateau: 0.45
            property real strength: 0.82
            fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
        }

        Flickable {
            id: flick
            anchors.right: parent.right
            anchors.rightMargin: mw.pad
            y: 12
            width: list.implicitWidth
            height: mw.listH
            contentWidth: width
            contentHeight: list.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            onContentHeightChanged: contentY = 0

            ColumnLayout {
                id: list
                width: flick.width
                spacing: 1

                Word {                           // back, in a submenu
                    visible: mw.stack.length > 0
                    text: "‹"
                    order: 0
                    onActivated: Qt.callLater(() => { const s = mw.stack.slice(); s.pop(); mw.stack = s })
                }

                Repeater {
                    model: mw.entries
                    Loader {
                        id: row
                        required property var modelData
                        required property int index
                        Layout.alignment: Qt.AlignRight
                        sourceComponent: modelData.isSeparator ? sep : entry
                        Component {
                            id: sep
                            Rectangle {
                                width: 70; height: 1
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Qt.rgba(mw.theme.fgDim.r, mw.theme.fgDim.g, mw.theme.fgDim.b, 0) }
                                    GradientStop { position: 0.5; color: Qt.rgba(mw.theme.fgDim.r, mw.theme.fgDim.g, mw.theme.fgDim.b, 0.5) }
                                    GradientStop { position: 1.0; color: Qt.rgba(mw.theme.fgDim.r, mw.theme.fgDim.g, mw.theme.fgDim.b, 0) }
                                }
                            }
                        }
                        Component {
                            id: entry
                            Word {
                                // Quickshell already unescapes DBus mnemonics: text is final
                                text: (row.modelData.text || "") + (row.modelData.hasChildren ? "  ›" : "")
                                enabledEntry: row.modelData.enabled
                                marked: row.modelData.buttonType !== 0 && row.modelData.checkState === Qt.Checked
                                order: row.index + 1
                                onActivated: {
                                    if (row.modelData.hasChildren) {
                                        // switch after this click has fully finished: the
                                        // clicked word is destroyed by the switch
                                        const t = row.modelData.text;
                                        Qt.callLater(() => { const s = mw.stack.slice(); if (s.length < 2) s.push(t); mw.stack = s });
                                    } else {
                                        row.modelData.triggered();
                                        if (!row.modelData.keep) mw.close();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // one entry: a word surfacing from the fog
    component Word: Item {
        id: w
        property alias text: t.text
        property bool enabledEntry: true
        property bool marked: false
        property int order: 0
        signal activated()
        Layout.alignment: Qt.AlignRight
        implicitWidth: t.implicitWidth + 16
        implicitHeight: 22
        // appear without touching layout: opacity + a small slide
        opacity: 0
        transform: Translate { id: slide; x: 10 }
        Component.onCompleted: if (mw.ready) rise.start()
        Connections { target: mw; function onReadyChanged() { if (mw.ready) rise.restart() } }
        SequentialAnimation {
            id: rise
            ScriptAction { script: { w.opacity = 0; slide.x = 10 } }
            PauseAnimation { duration: Math.min(8, w.order) * 25 }
            ParallelAnimation {
                NumberAnimation { target: w; property: "opacity"; to: 1; duration: 380; easing.type: Easing.OutCubic }
                NumberAnimation { target: slide; property: "x"; to: 0; duration: 420; easing.type: Easing.OutCubic }
            }
        }
        // fade near the viewport edge, only on a side where the list continues
        // position inside the visible part of the list (entries sit in a Loader, so their
        // own y is always 0 — using it blanked the whole list as soon as it scrolled)
        readonly property real vy: { flick.contentY; list.implicitHeight; return w.mapToItem(flick, 0, 0).y }
        readonly property real edge: Math.min(
            flick.atYBeginning ? 1 : Math.max(0, Math.min(1, w.vy / 28)),
            flick.atYEnd ? 1 : Math.max(0, Math.min(1, (flick.height - w.vy - w.height) / 28)))
        Rectangle {                       // selected: a dot of accent light
            opacity: w.edge
            visible: w.marked
            anchors.verticalCenter: parent.verticalCenter
            x: 2; width: 4; height: 4; radius: 2
            color: mw.theme.accent
        }
        Text {
            id: t
            opacity: w.edge
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            color: !w.enabledEntry ? Qt.rgba(mw.theme.fgDim.r, mw.theme.fgDim.g, mw.theme.fgDim.b, 0.45)
                 : hover.hovered ? mw.theme.fgWhite : mw.theme.fgDim
            Behavior on color { ColorAnimation { duration: 160 } }
            font.family: mw.theme.family
            font.pixelSize: 11
            font.letterSpacing: 0.4
        }
        HoverHandler { id: hover; enabled: w.enabledEntry; cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: w.enabledEntry; onTapped: w.activated() }
    }
}
