import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami

Item {
    id: glyph

    property string iconStyle: "sparkles_gradient"
    property int iconSize: 16
    property color color: "#ffffff"
    property color trackColor: Qt.rgba(color.r, color.g, color.b, 0.22)
    property color accentColor: color
    property bool showRing: false
    property real ringPercent: 100

    readonly property bool isMonochrome: iconStyle === "sparkles_mono" || iconStyle === "chip_mono"
    readonly property url iconSource: {
        if (iconStyle === "sparkles_mono") {
            return Qt.resolvedUrl("icons/ai-sparkles-mono.svg");
        }
        if (iconStyle === "chip_mono") {
            return Qt.resolvedUrl("icons/ai-chip-mono.svg");
        }
        if (iconStyle === "orb_gradient") {
            return Qt.resolvedUrl("icons/ai-orb-gradient.svg");
        }
        return Qt.resolvedUrl("icons/ai-sparkles-gradient.svg");
    }

    implicitWidth: showRing ? iconSize + 6 : iconSize
    implicitHeight: showRing ? iconSize + 6 : iconSize

    // Optional circular progress ring around the AI icon
    Shape {
        anchors.fill: parent
        visible: glyph.showRing
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: glyph.trackColor
            strokeWidth: 1.75
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: glyph.width / 2
                centerY: glyph.height / 2
                radiusX: Math.max(2, (glyph.width - 2.5) / 2)
                radiusY: Math.max(2, (glyph.height - 2.5) / 2)
                startAngle: -90
                sweepAngle: 360
            }
        }

        ShapePath {
            strokeColor: glyph.accentColor
            strokeWidth: 1.75
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: glyph.width / 2
                centerY: glyph.height / 2
                radiusX: Math.max(2, (glyph.width - 2.5) / 2)
                radiusY: Math.max(2, (glyph.height - 2.5) / 2)
                startAngle: -90
                sweepAngle: 3.6 * Math.max(0, Math.min(100, glyph.ringPercent))
            }
        }
    }

    Kirigami.Icon {
        anchors.centerIn: parent
        width: glyph.showRing ? Math.round(glyph.iconSize * 0.72) : glyph.iconSize
        height: width
        roundToIconSize: false
        smooth: true
        isMask: glyph.isMonochrome
        color: glyph.color
        source: glyph.iconSource
    }
}
