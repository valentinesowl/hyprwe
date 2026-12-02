// Main.qml — HWE SDDM greeter in the fog language (docs/fog-prototype/LANGUAGE.md), the
// same screen as the lock: no slab, no boxes, no buttons. The picture is softened and
// evenly fogged (ScrimOpacity = the theme's lock_fog: as dense as the words need for
// 4.5:1 over any picture); the password is typed ON a line that dissolves at both ends
// and opens around it; acts are words; focus is a dot of accent light; an error is a dot
// of urgent light, never red ink. Bare QtQuick only — no optional modules (a missing
// module would fail the greeter at the login screen).
import QtQuick 2.15

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: config.BgColor || "#11111b"

    readonly property color cBg: config.BgColor || "#11111b"
    readonly property color cFg: config.FgColor || "#cdd6f4"
    readonly property color cFgWhite: config.FgWhite || cFg
    readonly property color cAccent: config.Accent || "#cba6f7"
    readonly property color cErr: config.Error || "#f38ba8"
    readonly property color cScrim: config.ScrimColor || cBg
    readonly property string uiFont: config.FontFamily || "sans-serif"
    readonly property string currentLayout: {
        if (!keyboard.enabled || keyboard.layouts.length === 0)
            return "—";
        var index = Math.max(0, Math.min(keyboard.currentLayout, keyboard.layouts.length - 1));
        return keyboard.layouts[index].shortName.toUpperCase();
    }

    property int sessionIndex: sessionModel.lastIndex
    property var sessionNames: []
    property bool showPassword: false

    function rgba(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    function doLogin() {
        message.text = "";
        sddm.login(userField.text, passField.text, root.sessionIndex);
    }

    function nextLayout() {
        if (keyboard.enabled && keyboard.layouts.length > 0)
            keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length;
    }

    function nextSession() {
        if (root.sessionNames.length > 0)
            root.sessionIndex = (root.sessionIndex + 1) % root.sessionNames.length;
    }

    // The picture, softened: loaded tiny and scaled up smoothly — a blur with no module.
    Image {
        anchors.fill: parent
        source: config.Background || ""
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 192
        smooth: true
        mipmap: true
        asynchronous: true
        cache: true
        visible: source != ""
    }
    // Fog over everything, even: no edge anywhere.
    Rectangle {
        anchors.fill: parent
        color: cScrim
        opacity: Number(config.ScrimOpacity) || 0.94
    }

    Timer {
        id: ticker
        property var now: new Date()
        interval: 1000
        running: true
        repeat: true
        onTriggered: now = new Date()
    }

    // ── a word that can be acted on: dim → white, a dot of accent light when focused
    component Act: Item {
        id: act
        property alias text: label.text
        property bool lit: activeFocus || mouse.containsMouse
        signal activated()
        implicitWidth: label.implicitWidth + 16
        implicitHeight: 28
        activeFocusOnTab: true
        Keys.onReturnPressed: act.activated()
        Keys.onEnterPressed: act.activated()
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 0; width: 4; height: 4; radius: 2
            color: cAccent
            visible: act.activeFocus
        }
        Text {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            color: act.lit ? cFgWhite : cFg
            font.family: uiFont
            font.pixelSize: 11
            font.letterSpacing: 2.5
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { act.forceActiveFocus(); act.activated() }
        }
    }

    // ── time and date
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 - 240
        spacing: 10
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(ticker.now, "HH:mm")
            color: cFgWhite
            font.family: uiFont
            font.pixelSize: 80
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(ticker.now, "dddd · d MMMM")
            color: cFg
            font.family: uiFont
            font.pixelSize: 16
            font.letterSpacing: 2
        }
    }

    // ── who: the user, a word above the line (editable)
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 - 56
        width: 360
        height: 28
        Rectangle {                         // focused: a dot of accent light
            anchors.verticalCenter: parent.verticalCenter
            x: parent.width / 2 - Math.max(userField.contentWidth, userHint.implicitWidth) / 2 - 16
            width: 4; height: 4; radius: 2
            color: cAccent
            visible: userField.activeFocus
        }
        TextInput {
            id: userField
            anchors.fill: parent
            horizontalAlignment: TextInput.AlignHCenter
            verticalAlignment: TextInput.AlignVCenter
            color: cFgWhite
            selectionColor: rgba(cAccent, 0.35)
            font.family: uiFont
            font.pixelSize: 14
            font.letterSpacing: 2.5
            clip: true
            text: userModel.lastUser || ""
            activeFocusOnTab: true
            KeyNavigation.down: passField
            onAccepted: passField.forceActiveFocus()
        }
        Text {
            id: userHint
            anchors.centerIn: parent
            text: "USERNAME"
            color: cFg
            font.family: uiFont
            font.pixelSize: 11
            font.letterSpacing: 2.5
            visible: userField.text.length === 0
        }
    }

    // ── the line: two halves dissolving at their outer ends and toward the password
    Repeater {
        model: [-1, 1]
        Rectangle {
            required property int modelData
            readonly property real gap: Math.max(110, passField.contentWidth / 2 + 40)
            width: 460
            height: 1
            x: modelData < 0 ? root.width / 2 - gap - width : root.width / 2 + gap
            y: Math.round(root.height / 2)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: rgba(cFg, 0) }
                GradientStop { position: 0.5; color: rgba(cFg, 0.55) }
                GradientStop { position: 0.85; color: rgba(cFg, 0.55) }
                GradientStop { position: 1.0; color: rgba(cFg, 0) }
            }
            // stops run outer → inner: mirror the right half
            transform: Scale { origin.x: width / 2; xScale: modelData < 0 ? 1 : -1 }
        }
    }

    // ── the password, on the line
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height / 2) - 16
        width: 200
        height: 32
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: parent.width / 2 - Math.max(passField.contentWidth, passHint.implicitWidth) / 2 - 16
            width: 4; height: 4; radius: 2
            color: cAccent
            visible: passField.activeFocus
        }
        TextInput {
            id: passField
            anchors.fill: parent
            horizontalAlignment: TextInput.AlignHCenter
            verticalAlignment: TextInput.AlignVCenter
            color: cFgWhite
            selectionColor: rgba(cAccent, 0.35)
            font.family: uiFont
            font.pixelSize: 15
            font.letterSpacing: 4
            clip: true
            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
            passwordCharacter: "•"
            activeFocusOnTab: true
            KeyNavigation.down: loginButton
            onAccepted: root.doLogin()
        }
        Text {
            id: passHint
            anchors.centerIn: parent
            text: "PASSWORD"
            color: cFg
            font.family: uiFont
            font.pixelSize: 11
            font.letterSpacing: 2.5
            visible: passField.text.length === 0
        }
    }

    // ── under the line: layout, Caps Lock, the message, log in
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height / 2) + 22
        spacing: 10

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 18
            Act {
                id: layoutWord
                text: root.currentLayout
                onActivated: root.nextLayout()
            }
            Row {                               // Caps Lock: a dot of urgent light + words
                anchors.verticalCenter: parent.verticalCenter
                visible: keyboard.capsLock
                spacing: 8
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5; color: cErr }
                Text {
                    text: "CAPS LOCK"
                    color: cFgWhite
                    font.family: uiFont
                    font.pixelSize: 11
                    font.letterSpacing: 2.5
                }
            }
        }

        Row {                                   // a failure: urgent light, the words in text colour
            anchors.horizontalCenter: parent.horizontalCenter
            visible: message.text !== ""
            spacing: 10
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: 2.5; color: cErr }
            Text {
                id: message
                width: Math.min(implicitWidth, 680)
                horizontalAlignment: Text.AlignHCenter
                color: cFgWhite
                font.family: uiFont
                font.pixelSize: 13
                wrapMode: Text.WordWrap
                text: ""
            }
        }

        Act {
            id: loginButton
            anchors.horizontalCenter: parent.horizontalCenter
            text: "LOG IN"
            KeyNavigation.down: sessionButton
            onActivated: root.doLogin()             // Enter, Return or a click (Act)
        }
    }

    // ── the corners: session (left), reboot and shutdown (right) — words, not buttons
    Repeater {
        model: sessionModel
        // a new array, not push(): a mutated array never notified the session word
        Item { Component.onCompleted: root.sessionNames = root.sessionNames.concat([model.name]) }
    }
    Act {
        id: sessionButton
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 28
        text: "SESSION  " + (root.sessionNames[root.sessionIndex] || "default").toUpperCase()
        KeyNavigation.right: shutdownButton
        KeyNavigation.down: shutdownButton
        onActivated: root.nextSession()
    }
    Row {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 28
        spacing: 22
        Act {
            id: shutdownButton
            text: "SHUTDOWN"
            visible: sddm.canPowerOff
            KeyNavigation.right: rebootButton
            onActivated: sddm.powerOff()
        }
        Act {
            id: rebootButton
            text: "REBOOT"
            visible: sddm.canReboot
            KeyNavigation.left: shutdownButton
            KeyNavigation.up: loginButton
            onActivated: sddm.reboot()
        }
    }

    Shortcut {
        sequence: "Ctrl+H"
        onActivated: root.showPassword = !root.showPassword
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            message.text = "Login failed — check the username, the password, the layout and Caps Lock";
            passField.text = "";
            passField.forceActiveFocus();
        }
        function onInformationMessage(msg) { message.text = msg; }
    }

    Component.onCompleted: {
        if (userField.text.length > 0)
            passField.forceActiveFocus();
        else
            userField.forceActiveFocus();
    }
}
