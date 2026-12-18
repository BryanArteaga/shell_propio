import QtQuick
import "../../services" as Services
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    property int borderHeight: 0
    property int cornerRadius: 16
    property color frameColor: Services.ShellConfig.bgPrimary

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.namespace: "shell-propio-frame"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Empty mask makes the entire frame window click-through
    mask: Region {}

    component InvertedCorner: Shape {
        id: corner
        width: root.cornerRadius
        height: root.cornerRadius
        preferredRendererType: Shape.CurveRenderer
        transformOrigin: Item.Center

        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillColor: root.frameColor

            startX: 0
            startY: 0
            PathLine { x: root.cornerRadius; y: 0 }
            PathArc {
                x: 0
                y: root.cornerRadius
                radiusX: root.cornerRadius
                radiusY: root.cornerRadius
                direction: PathArc.Counterclockwise
            }
            PathLine { x: 0; y: 0 }
        }
    }

    // Continuous pure black top border
    Rectangle {
        x: 0
        y: 0
        width: parent.width
        height: root.borderHeight
        color: root.frameColor
    }

    // Top-left inverted corner
    InvertedCorner {
        x: 0
        y: root.borderHeight
        rotation: 0
    }

    // Top-right inverted corner
    InvertedCorner {
        x: parent.width - root.cornerRadius
        y: root.borderHeight
        rotation: 90
    }

    // Bottom-right inverted corner
    InvertedCorner {
        x: parent.width - root.cornerRadius
        y: parent.height - root.cornerRadius
        rotation: 180
    }

    // Bottom-left inverted corner
    InvertedCorner {
        x: 0
        y: parent.height - root.cornerRadius
        rotation: 270
    }
}
