import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../services" as Services

Item {
    id: root

    property int notchHeight: 34
    property int curveRadius: 16
    property color fillColor: Services.ShellConfig.bgPrimary
    property int contentWidth: 200
    property int horizontalPadding: 14
    property int fixedWidth: -1

    readonly property real minWidth: curveRadius * 4 + 24

    implicitHeight: notchHeight
    implicitWidth: fixedWidth > 0
        ? fixedWidth : Math.max(minWidth, contentWidth + curveRadius * 4 + horizontalPadding * 2)
    width: implicitWidth
    height: notchHeight

    Shape {
        id: notchShape
        anchors.fill: parent
        visible: false
        asynchronous: true
        layer.enabled: true
        preferredRendererType: Shape.CurveRenderer

        readonly property real r: root.curveRadius
        readonly property real h: root.notchHeight
        readonly property real w: Math.max(width, r * 4)

        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.fillColor

            startX: 0
            startY: 0

            // Top-left concave curve joining y:0 top frame
            PathArc {
                x: notchShape.r
                y: notchShape.r
                radiusX: notchShape.r
                radiusY: notchShape.r
                direction: PathArc.Clockwise
            }

            // Short vertical transition when height > 2 * radius
            PathLine {
                x: notchShape.r
                y: notchShape.h - notchShape.r
            }

            // Bottom-left convex curve
            PathArc {
                x: notchShape.r * 2
                y: notchShape.h
                radiusX: notchShape.r
                radiusY: notchShape.r
                direction: PathArc.Counterclockwise
            }

            // Bottom flat edge
            PathLine {
                x: notchShape.w - notchShape.r * 2
                y: notchShape.h
            }

            // Bottom-right convex curve
            PathArc {
                x: notchShape.w - notchShape.r
                y: notchShape.h - notchShape.r
                radiusX: notchShape.r
                radiusY: notchShape.r
                direction: PathArc.Counterclockwise
            }

            // Short vertical transition
            PathLine {
                x: notchShape.w - notchShape.r
                y: notchShape.r
            }

            // Top-right concave curve joining y:0 top frame
            PathArc {
                x: notchShape.w
                y: 0
                radiusX: notchShape.r
                radiusY: notchShape.r
                direction: PathArc.Clockwise
            }

            PathLine {
                x: 0
                y: 0
            }
        }
    }

    MultiEffect {
        anchors.fill: notchShape
        source: notchShape
        autoPaddingEnabled: true
        shadowEnabled: true
        shadowColor: "#80000000"
        shadowBlur: 0.45
        shadowVerticalOffset: 3
        shadowHorizontalOffset: 0
    }
}
