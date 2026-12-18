import QtQuick
import QtQuick.Shapes
import "../../services" as Services

Item {
    id: root

    property int notchHeight: 34
    property int curveRadius: 16
    property color fillColor: Services.ShellConfig.bgPrimary
    property int contentWidth: 200
    property int horizontalPadding: 14
    property int fixedWidth: -1
    property bool inverted: false

    readonly property real minWidth: curveRadius * 4 + 24

    implicitHeight: notchHeight
    implicitWidth: fixedWidth > 0
        ? fixedWidth : Math.max(minWidth, contentWidth + curveRadius * 4 + horizontalPadding * 2)
    width: implicitWidth
    height: notchHeight

    readonly property real r: root.curveRadius
    readonly property real h: Math.max(r * 2, root.notchHeight)
    readonly property real w: Math.max(width, r * 4)

    Shape {
        id: shadowShape
        anchors.fill: parent
        asynchronous: false
        preferredRendererType: Shape.CurveRenderer
        transform: [
            Translate { y: root.inverted ? -2 : 2 },
            Scale {
                origin.x: shadowShape.width / 2
                origin.y: shadowShape.height / 2
                yScale: root.inverted ? -1 : 1
            }
        ]

        ShapePath {
            strokeWidth: 4
            strokeColor: "#14000000"
            fillColor: "#24000000"

            startX: 0
            startY: 0
            PathArc { x: root.r; y: root.r; radiusX: root.r; radiusY: root.r; direction: PathArc.Clockwise }
            PathLine { x: root.r; y: root.h - root.r }
            PathArc { x: root.r * 2; y: root.h; radiusX: root.r; radiusY: root.r; direction: PathArc.Counterclockwise }
            PathLine { x: root.w - root.r * 2; y: root.h }
            PathArc { x: root.w - root.r; y: root.h - root.r; radiusX: root.r; radiusY: root.r; direction: PathArc.Counterclockwise }
            PathLine { x: root.w - root.r; y: root.r }
            PathArc { x: root.w; y: 0; radiusX: root.r; radiusY: root.r; direction: PathArc.Clockwise }
            PathLine { x: 0; y: 0 }
        }
    }

    Shape {
        id: notchShape
        anchors.fill: parent
        asynchronous: false
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            origin.x: notchShape.width / 2
            origin.y: notchShape.height / 2
            yScale: root.inverted ? -1 : 1
        }

        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.fillColor

            startX: 0
            startY: 0

            PathArc {
                x: root.r
                y: root.r
                radiusX: root.r
                radiusY: root.r
                direction: PathArc.Clockwise
            }

            PathLine {
                x: root.r
                y: root.h - root.r
            }

            PathArc {
                x: root.r * 2
                y: root.h
                radiusX: root.r
                radiusY: root.r
                direction: PathArc.Counterclockwise
            }

            PathLine {
                x: root.w - root.r * 2
                y: root.h
            }

            PathArc {
                x: root.w - root.r
                y: root.h - root.r
                radiusX: root.r
                radiusY: root.r
                direction: PathArc.Counterclockwise
            }

            PathLine {
                x: root.w - root.r
                y: root.r
            }

            PathArc {
                x: root.w
                y: 0
                radiusX: root.r
                radiusY: root.r
                direction: PathArc.Clockwise
            }

            PathLine {
                x: 0
                y: 0
            }
        }
    }
}
