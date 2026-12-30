pragma ComponentBehavior: Bound
// Full-screen preview. All state is local until the existing picker confirms
// a pair of indices. No desktop config is ever rendered while browsing.
import QtQuick
import "Atmosphere.js" as Air

Item {
    id: stage
    required property var picker
    readonly property var rows: picker.shownItems
    readonly property var current: rows[picker.sel] ?? null
    readonly property var scene: current?.scene ?? ({})
    readonly property var walls: scene.walls ?? []
    readonly property string mood: scene.atmosphere ?? "off"
    readonly property var profile: Air.profile(mood)
    // The Rust and Frost display fonts are optional on a fresh install.
    readonly property var faces: Qt.fontFamilies()
    readonly property bool motion: picker.theme.motion && scene.motion !== false
    readonly property int duration: motion ? profile.ms : 0
    readonly property var colours: scene.sem ?? picker.theme.sem
    readonly property color ground: colours.bg_dark ?? picker.theme.bgDark
    readonly property color ink: colours.fg_white ?? picker.theme.fgWhite
    readonly property color accent: colours.accent ?? picker.theme.accent
    property bool effects: true
    property var choices: ({})
    readonly property int picture: current ? choices[current.idx] ?? 0 : 0
    readonly property string path: walls[picture] ?? ""
    clip: true
    readonly property bool small: width < 760
    readonly property real step: Math.min(64, height * (small ? .046 : .056))
    readonly property real breath: Math.min(height * .072, width * .052)
    readonly property real indent: width * .09
    readonly property real middle: height * (small ? .37 : .49)

    function choose(i) {
        if (!current || i < 0 || i >= walls.length) return;
        const copy = Object.assign({}, choices);
        copy[current.idx] = i;
        choices = copy;
    }
    function stepWall(d) {
        if (walls.length) choose((picture + d + walls.length) % walls.length);
    }
    function distance(i) {
        const n = rows.length;
        if (!n) return 0;
        const d = (i - picker.sel + n) % n;
        return d * 2 >= n ? d - n : d;
    }
    function title(row) {
        if (row.text === "Catppuccin Mocha") return "Mocha";
        if (row.text === "Default Crimson") return "Crimson";
        return row.text;
    }
    function number(i) { return String(i).padStart(2, "0") }
    function contain() { if (walls.length) film.positionViewAtIndex(picture, GridView.Contain) }
    onPictureChanged: Qt.callLater(contain)
    onWallsChanged: Qt.callLater(contain)
    onWidthChanged: Qt.callLater(contain)

    Rectangle { anchors.fill: parent; color: stage.ground }
    Image {
        id: photo
        anchors.fill: parent
        anchors.topMargin: -stage.picker.bandH
        source: Air.fileUrl(stage.path)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        retainWhileLoading: true
        cache: false
        sourceSize: Qt.size(stage.width, stage.height)
        onStatusChanged: if (status === Image.Ready && stage.motion) emerge.restart()
        NumberAnimation {
            id: emerge
            target: photo; property: "opacity"; from: .58; to: 1
            duration: stage.duration; easing.type: Easing.OutCubic
        }
    }
    Atmosphere {
        id: air
        anchors.fill: parent
        path: stage.effects ? stage.path : ""
        colours: stage.colours
        mood: stage.mood
        animate: stage.motion && stage.picker.shown
    }
    ShaderEffect {
        anchors.fill: parent
        property vector2d sizev: Qt.vector2d(width, height)
        property vector2d centerv: Qt.vector2d(0, stage.middle)
        property vector2d radiiv: Qt.vector2d(width * (stage.small ? .97 : .58), height * 1.16)
        property color tone: stage.ground
        property real plateau: .32
        property real strength: .93
        fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Math.max(parent.height * .35, film.height + 80)
        gradient: Gradient {
            GradientStop { position: 0; color: stage.picker.rgba(stage.ground, 0) }
            GradientStop { position: 1; color: stage.picker.rgba(stage.ground, .95) }
        }
    }
    Rectangle {
        width: parent.width; height: Math.min(64, stage.height * .065)
        gradient: Gradient {
            GradientStop { position: 0; color: stage.picker.theme.bgDark }
            GradientStop { position: 1; color: stage.picker.rgba(stage.picker.theme.bgDark, 0) }
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: stage.picker.dismiss()
        onWheel: e => stage.picker.move(e.angleDelta.y > 0 ? -1 : 1)
    }
    Repeater {
        model: stage.rows
        Item {
            id: row
            required property int index
            required property var modelData
            readonly property int d: stage.distance(index)
            readonly property bool selected: d === 0
            readonly property var style: Air.profile(modelData.scene?.atmosphere)
            readonly property real size: Math.min(stage.width * (stage.small ? .105 : .075), stage.height * .12)
            readonly property real place: stage.middle + d * stage.step + Math.sign(d) * stage.breath
            property real center: place
            Behavior on center {
                enabled: stage.motion && Math.abs(row.place - row.center) < stage.step * 4
                NumberAnimation { duration: Math.min(stage.duration, 370); easing.type: Easing.OutCubic }
            }
            visible: d >= (stage.small ? -5 : -6) && d <= (stage.small ? 3 : 5)
            x: stage.indent
            y: center - height / 2
            width: stage.small ? stage.width * .86 : stage.width * .42
            height: stage.step + (selected ? stage.breath : 0)
            z: selected ? 1 : 0
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: stage.title(row.modelData)
                textFormat: Text.PlainText
                width: parent.width
                elide: Text.ElideRight
                font.family: "Sans Serif"
                font.pixelSize: Math.min(stage.step * .53, Math.max(14, Math.min(22, stage.width * .012)))
                color: stage.ink
                opacity: row.selected ? 0 : Math.max(.74, .96 - Math.abs(row.d) * .035)
                Behavior on opacity { NumberAnimation { duration: stage.motion ? 140 : 0 } }
            }
            Loader {
                anchors.fill: parent
                active: row.selected
                sourceComponent: Item {
                    Rectangle {
                        width: stage.indent * .77; height: 1
                        anchors { right: parent.left; rightMargin: stage.indent * .23; verticalCenter: parent.verticalCenter }
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: stage.picker.rgba(stage.accent, 0) }
                            GradientStop { position: 1; color: stage.accent }
                        }
                    }
                    ShaderEffect {
                        x: -stage.indent * .23 - 28; y: parent.height / 2 - 28
                        width: 56; height: 56
                        property vector2d sizev: Qt.vector2d(56,56)
                        property vector2d centerv: Qt.vector2d(28,28)
                        property vector2d radiiv: Qt.vector2d(28,28)
                        property color tone: stage.accent
                        property real plateau: 0
                        property real strength: .45
                        fragmentShader: Qt.resolvedUrl("cloud.frag.qsb")
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: -stage.indent * .23 - 3
                        width: 6; height: 6; radius: 3; color: stage.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: stage.step + stage.breath * 1.8
                        verticalAlignment: Text.AlignVCenter
                        text: stage.title(row.modelData)
                        textFormat: Text.PlainText
                        readonly property bool missingFace: !stage.faces.includes(row.style.face)
                        font.family: missingFace ? (row.style.fallback ?? "Noto Sans") : row.style.face
                        font.weight: missingFace ? (row.style.fallbackWeight ?? row.style.weight ?? 400)
                                                 : (row.style.weight ?? 400)
                        font.styleName: row.style.styleName ?? ""
                        font.variableAxes: row.style.axes ?? ({})
                        font.italic: row.style.italic ?? false
                        font.capitalization: row.style.caps ? Font.AllUppercase : Font.MixedCase
                        font.pixelSize: row.size * (row.style.scale ?? 1)
                        font.letterSpacing: row.size * (row.style.spacing ?? 0)
                        fontSizeMode: Text.Fit
                        minimumPixelSize: 16
                        elide: Text.ElideRight
                        color: stage.ink
                        style: row.style.mode === 2 ? Text.Raised : Text.Normal
                        styleColor: stage.accent
                        NumberAnimation on opacity {
                            from: .25; to: 1; duration: stage.duration; easing.type: Easing.OutCubic
                        }
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (row.selected) stage.picker.accept(); else stage.picker.sel = row.index
                onWheel: e => stage.picker.move(e.angleDelta.y > 0 ? -1 : 1)
            }
        }
    }
    Text {
        visible: !stage.current
        x: stage.indent; y: stage.middle
        text: "No matches"; color: stage.ink; font.pixelSize: 18
    }
    Row {
        x: stage.indent
        anchors { bottom: parent.bottom; bottomMargin: stage.height * .046 }
        spacing: 30
        Repeater {
            model: ["Apply  ↵", "Cancel  Esc"]
            Text {
                required property int index
                required property string modelData
                text: modelData; color: stage.ink
                opacity: index ? .8 : 1
                font.family: "Sans Serif"; font.weight: Font.Medium
                font.pixelSize: Math.min(18, Math.max(14, stage.width * .011))
                MouseArea {
                    anchors.fill: parent; anchors.margins: -9
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (parent.index) stage.picker.dismiss(); else stage.picker.accept()
                }
            }
        }
    }
    GridView {
        id: film
        readonly property int n: stage.walls.length
        readonly property int cols: Math.max(1, Math.min(8, n <= 8 ? n : Math.ceil(n / 2)))
        readonly property real available: stage.width * (stage.small ? .82 : .49)
        visible: n > 1
        model: stage.walls
        anchors { right: parent.right; rightMargin: stage.width * .05; bottom: parent.bottom
                  bottomMargin: stage.height * (stage.small ? .115 : .046) }
        width: cellWidth * cols
        height: cellHeight * Math.min(2, Math.ceil(n / cols))
        cellWidth: Math.floor(Math.min(available / cols, stage.width * .145, stage.height * .143))
        cellHeight: Math.floor((cellWidth - 8) * 9 / 16) + 13
        currentIndex: stage.picture
        interactive: false; clip: true
        delegate: Item {
            id: thumb
            required property int index
            required property string modelData
            readonly property bool on: index === stage.picture
            width: film.cellWidth; height: film.cellHeight
            Image {
                anchors { fill: parent; leftMargin: 4; rightMargin: 4; topMargin: thumb.on ? 0 : 3; bottomMargin: thumb.on ? 13 : 10 }
                source: Air.fileUrl(thumb.modelData)
                asynchronous: true
                sourceSize: Qt.size(320,180)
                fillMode: Image.PreserveAspectCrop
                opacity: thumb.on || pointer.containsMouse ? 1 : .9
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: 1
                    border.color: stage.picker.rgba(stage.ink, pointer.containsMouse ? .48 : .12)
                }
                Behavior on opacity { NumberAnimation { duration: stage.motion ? 180 : 0 } }
            }
            Rectangle {
                visible: thumb.on
                y: parent.height - 9; width: parent.width; height: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: stage.picker.rgba(stage.accent,0) }
                    GradientStop { position: .5; color: stage.accent }
                    GradientStop { position: 1; color: stage.picker.rgba(stage.accent,0) }
                }
            }
            MouseArea {
                id: pointer
                anchors.fill: parent; hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: stage.choose(thumb.index)
                onWheel: e => stage.stepWall(e.angleDelta.y > 0 ? -1 : 1)
            }
        }
    }
    Item {
        visible: stage.walls.length > 1
        anchors { bottom: film.top; bottomMargin: 12; left: film.left; right: film.right }
        height: 16
        Text {
            anchors.left: parent.left
            text: "WALL  ‹ ›"; color: stage.ink; font.family: stage.picker.theme.family
            font.pixelSize: 11; font.letterSpacing: 1.4
        }
        Text {
            anchors.right: parent.right
            text: stage.number(stage.picture + 1) + " / " + stage.number(stage.walls.length)
            color: stage.ink; font.family: stage.picker.theme.family; font.pixelSize: 11
        }
    }
}
