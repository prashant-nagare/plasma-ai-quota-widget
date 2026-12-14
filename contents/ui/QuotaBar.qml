import QtQuick

Rectangle {
    id: bar
    property real percent: 0
    property color fillColor: "#34c759"
    property color inkColor: "#ffffff"
    property real trackOpacity: 0.18

    readonly property real fraction: Math.max(0, Math.min(100, Number(percent) || 0)) / 100

    implicitWidth: 36
    implicitHeight: 6
    radius: height / 2
    color: Qt.rgba(inkColor.r, inkColor.g, inkColor.b, trackOpacity)

    Rectangle {
        id: fill
        height: bar.height
        radius: bar.radius
        width: bar.fraction > 0 ? Math.max(bar.height, bar.width * bar.fraction) : 0
        color: bar.fillColor

        Behavior on width {
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutCubic
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: 180
            }
        }
    }
}
