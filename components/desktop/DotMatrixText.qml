import QtQuick
import "../../services" as Services

Item {
    id: root

    property string text: ""
    property color color: Services.ShellConfig.textPrimary
    property real maxDotSize: 20
    property real dotGapRatio: 0.1
    readonly property real dotPitch: Math.max(1, Math.min(root.maxDotSize,
        Math.min(root.height / 7, root.width / Math.max(1,
            root.text.length * 5 + Math.max(0, root.text.length - 1) * 0.35))))
    readonly property real dotDiameter: root.dotPitch * (1 - root.dotGapRatio)
    implicitWidth: (root.text.length * 5
        + Math.max(0, root.text.length - 1) * 0.35) * root.dotPitch
    implicitHeight: 7 * root.dotPitch

    function patternFor(character) {
        switch (character) {
        case "0": return "01110100011001110101110011000101110";
        case "1": return "00100011000010000100001000010001110";
        case "2": return "01110100010000100010001000100011111";
        case "3": return "11110000010000101110000010000111110";
        case "4": return "00010001100101010010111110001000010";
        case "5": return "11111100001000011110000010000111110";
        case "6": return "01110100001000011110100011000101110";
        case "7": return "11111000010001000100010000100001000";
        case "8": return "01110100011000101110100011000101110";
        case "9": return "01110100011000101111000010000101110";
        case ":":
            return "00100011100010000000001000111000100";
        default: return "00000000000000000000000000000000000";
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: root.dotPitch * 0.35

        Repeater {
            model: root.text.length

            delegate: Item {
                required property int index
                readonly property string character: root.text.charAt(index)
                readonly property string pattern: root.patternFor(character)
                width: 5 * root.dotPitch
                height: 7 * root.dotPitch

                Repeater {
                    model: 35

                    delegate: Rectangle {
                        required property int index
                        readonly property int row: Math.floor(index / 5)
                        readonly property int column: index % 5
                        width: root.dotDiameter
                        height: width
                        radius: width / 2
                        x: column * root.dotPitch
                            + (root.dotPitch - width) / 2
                        y: row * root.dotPitch
                            + (root.dotPitch - height) / 2
                        visible: parent.pattern.charAt(index) === "1"
                        color: root.color
                    }
                }
            }
        }
    }
}
