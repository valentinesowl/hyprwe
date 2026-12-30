pragma ComponentBehavior: Bound
// Shared by the real wallpaper and the theme preview. The layer stays cached
// between ticks. A workspace with windows needs no atmosphere animation.
import QtQuick
import Quickshell.Io
import "Atmosphere.js" as Air

Item {
    id: air
    required property string path
    required property string mood
    required property var colours
    required property bool animate
    property bool desktop: false
    readonly property var profile: Air.profile(mood)
    readonly property color key: colours[profile.key] || colours.accent || "transparent"
    readonly property color fill: colours[profile.fill] || key
    property var light: ({ x: .62, y: .38, levels: [] })
    visible: profile.mode > 0 && path !== ""
    readonly property int probeW: Math.max(1, Math.round(84 * width / Math.max(1, height)))
    readonly property string wanted: visible && width && height ? probeW + ":" + path : ""
    onWantedChanged: {
        light = { x: .62, y: .38, levels: [] };
        if (wanted) delay.restart();
    }
    Timer {
        id: delay
        interval: 130
        onTriggered: {
            if (!air.wanted || sample.running) return;
            const size = air.probeW + "x84";
            sample.key = air.wanted;
            sample.command = ["magick", air.path + "[0]", "-thumbnail", size + "^", "-gravity",
                              "center", "-extent", size, "-resize", "24x14!", "-alpha", "off",
                              "-colorspace", "Gray", "-depth", "8", "txt:-"];
            sample.running = true;
        }
    }
    Process {
        id: sample
        property string key
        stdout: StdioCollector {
            onStreamFinished: {
                if (air.wanted !== sample.key) return;
                air.light = Air.sample(text);
            }
        }
        onExited: if (air.wanted && sample.key !== air.wanted) delay.restart()
    }
    Timer {
        interval: air.desktop ? 66 : 40
        running: air.visible && air.animate && !(air.desktop && air.mood === "neon")
                 && ![5, 11, 12].includes(air.profile.mode)
        repeat: true
        onTriggered: field.seconds += interval / 1000
    }
    ShaderEffect {
        id: field
        anchors.fill: parent
        property color keyLight: air.key
        property color fillLight: air.fill
        property vector2d origin: Qt.vector2d(air.light.x, air.light.y)
        property real mode: air.profile.mode
        property real seconds: 0
        property real aspect: width / Math.max(1, height)
        property real desktop: air.desktop ? 1 : 0
        layer.enabled: air.visible
        layer.smooth: true
        layer.textureSize: Qt.size(Math.min(960, width), Math.min(540, height))
        fragmentShader: Qt.resolvedUrl("atmosphere.frag.qsb")
    }
}
