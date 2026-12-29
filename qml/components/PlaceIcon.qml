pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

// Unified 24-unit line icons matching Omarchy's Folio (MIT) so Places rows
// share Folio's stroke weight and corner style instead of mixing system icon
// themes through Qt's theme engine.
Item {
    id: root

    property string glyphName: "folder"
    property color color: "white"
    property real strokeWidth: 1.6
    property bool rounded: false
    readonly property real cornerRadius: rounded ? 2 : 0
    readonly property real glyphScale: Math.min(width, height) / 24
    readonly property string svgPath: {
        switch (glyphName) {
        case "home":
            return homePath();
        case "documents":
            return pagePath() + "M9 12h6M9 16h6";
        case "downloads":
            return "M12 4v11M7 10l5 5 5-5M4 20h16";
        case "pictures":
            return boxPath(3, 5, 18, 14, cornerRadius) + "M3 16l5-5 4 4 3-3 6 6" + circlePath(16, 9, 1.5);
        case "music":
            return "M9 17V5l11-2v12" + circlePath(6.5, 17, 2.5) + circlePath(17.5, 15, 2.5);
        case "videos":
            return boxPath(3, 5, 18, 14, cornerRadius) + "M10 9v6l5-3z";
        case "recent":
            return circlePath(12, 12, 9) + "M12 7v5l3 2";
        case "starred":
            return "M12 3.5L14.6 8.9L20.5 9.7L16.2 13.8L17.2 19.7L12 16.9L6.8 19.7L7.8 13.8L3.5 9.7L9.4 8.9Z";
        case "tailnet":
            return circlePath(12, 5, 2.5) + circlePath(5, 18, 2.5) + circlePath(19, 18, 2.5) + "M10.8 7.2L6.2 15.8M13.2 7.2l4.6 8.6M7.5 18h9";
        case "trash":
            return "M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13";
        default:
            return folderPath();
        }
    }

    function circlePath(cx, cy, radius) {
        return "M" + (cx - radius) + " " + cy + "a" + radius + " " + radius + " 0 1 0 " + (2 * radius) + " 0a" + radius + " " + radius + " 0 1 0 " + (-2 * radius) + " 0";
    }

    function boxPath(x, y, w, h, rad) {
        if (rad <= 0)
            return "M" + x + " " + y + "h" + w + "v" + h + "h" + (-w) + "z";
        const x2 = x + w;
        const y2 = y + h;
        return "M" + (x + rad) + " " + y + "H" + (x2 - rad) + "Q" + x2 + " " + y + " " + x2 + " " + (y + rad) + "V" + (y2 - rad) + "Q" + x2 + " " + y2 + " " + (x2 - rad) + " " + y2 + "H" + (x + rad) + "Q" + x + " " + y2 + " " + x + " " + (y2 - rad) + "V" + (y + rad) + "Q" + x + " " + y + " " + (x + rad) + " " + y + "Z";
    }

    function pagePath() {
        if (cornerRadius <= 0)
            return "M6 3h8l4 4v14H6zM14 3v4h4";
        return "M8 3H14L18 7V19Q18 21 16 21H8Q6 21 6 19V5Q6 3 8 3ZM14 3v4h4";
    }

    function folderPath() {
        if (cornerRadius <= 0)
            return "M3 6h7l2 2h9v11H3z";
        return "M3 8Q3 6 5 6H10L12 8H19Q21 8 21 10V17Q21 19 19 19H5Q3 19 3 17Z";
    }

    function homePath() {
        if (cornerRadius <= 0)
            return "M3 11L12 4L21 11M5 9.5V20H19V9.5M9.5 20V14H14.5V20";
        return "M3 11L12 4L21 11M5 9.5V18Q5 20 7 20H17Q19 20 19 18V9.5M9.5 20V14H14.5V20";
    }

    implicitWidth: 18
    implicitHeight: 18

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.color
            fillColor: "transparent"
            strokeWidth: root.strokeWidth
            capStyle: root.rounded ? ShapePath.RoundCap : ShapePath.SquareCap
            joinStyle: root.rounded ? ShapePath.RoundJoin : ShapePath.MiterJoin
            scale: Qt.size(root.glyphScale, root.glyphScale)

            PathSvg {
                path: root.svgPath
            }
        }
    }
}
