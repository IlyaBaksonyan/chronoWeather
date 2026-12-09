import QtQuick
import QtQuick.Shapes
import Yasb.Themes

Item {
    id: root
    required property Theme theme
    property real sunriseMin: 562
    property real sunsetMin: 1010
    property real nowMin: 678
    property string sunriseText: "09:22"
    property string sunsetText: "16:50"
    property color progressColor: "#f9e2af"
    property color labelColor: theme.colors.textSecondary
    property real introFactor: 1.0

    readonly property real labelH: 16
    readonly property real inset: 4
    readonly property real arcW: Math.max(10, width - 2 * inset)
    readonly property real arcH: Math.max(10, height - labelH - 4)
    readonly property real rawProgress: sunsetMin > sunriseMin ? (nowMin - sunriseMin) / (sunsetMin - sunriseMin) : -1
    readonly property bool sunUp: rawProgress >= 0 && rawProgress <= 1
    readonly property real targetProgress: Math.max(0, Math.min(1, rawProgress)) * introFactor

    property real shownProgress: targetProgress
    Behavior on shownProgress { NumberAnimation { duration: 850; easing.type: Easing.OutCubic } }

    readonly property real angle: Math.PI * (1 - shownProgress)
    readonly property real sunX: inset + arcW / 2 + (arcW / 2) * Math.cos(angle)
    readonly property real arcRy: Math.max(0, arcH - inset)
    readonly property real sunY: arcH - arcRy * Math.sin(angle)
    readonly property real gap: 0.11
    readonly property real activeEnd: sunUp ? angle : (rawProgress > 1 ? 0 : Math.PI)
    readonly property real trackStart: sunUp ? angle - gap : Math.PI
    readonly property string arcRadii: (arcW / 2) + " " + arcRy

    function px(a) { return inset + arcW / 2 + (arcW / 2) * Math.cos(a) }
    function py(a) { return arcH - arcRy * Math.sin(a) }

    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 4

        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: root.arcH
                GradientStop { position: 0.0; color: Qt.alpha(root.progressColor, 0.14) }
                GradientStop { position: 1.0; color: Qt.alpha(root.progressColor, 0.0) }
            }
            PathSvg {
                path: root.sunUp && root.shownProgress > 0.001
                    ? "M " + root.inset + " " + root.arcH + " A " + root.arcRadii + " 0 0 1 " + root.sunX + " " + root.sunY + " L " + root.sunX + " " + root.arcH + " Z"
                    : ""
            }
        }

        ShapePath {
            strokeColor: Qt.alpha(root.progressColor, 0.25)
            strokeWidth: 4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg {
                path: root.trackStart > 0.02
                    ? "M " + root.px(root.trackStart) + " " + root.py(root.trackStart) + " A " + root.arcRadii + " 0 0 1 " + (root.inset + root.arcW) + " " + root.arcH
                    : ""
            }
        }

        ShapePath {
            strokeColor: root.progressColor
            strokeWidth: 4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg {
                path: root.activeEnd < Math.PI - 0.02
                    ? "M " + root.inset + " " + root.arcH + " A " + root.arcRadii + " 0 0 1 " + root.px(root.activeEnd) + " " + root.py(root.activeEnd)
                    : ""
            }
        }
    }

    Rectangle {
        visible: root.sunUp
        width: 12; height: 12; radius: 6
        x: root.sunX - 6; y: root.sunY - 6
        color: root.progressColor
    }

    Text {
        x: root.inset; anchors.bottom: parent.bottom
        text: root.sunriseText; font.family: root.theme.popup.font.family
        font.bold: true; font.pixelSize: 11; color: root.labelColor
    }

    Text {
        x: root.inset + root.arcW - width; anchors.bottom: parent.bottom
        text: root.sunsetText; font.family: root.theme.popup.font.family
        font.bold: true; font.pixelSize: 11; color: root.labelColor
    }
}
