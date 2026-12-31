pragma Singleton

import QtQuick

QtObject {
    property color selectedAccentFill: "#334488ff"
    property real spacingScale: 1
    property real fontScale: 1
    property bool barScaleWithFont: false
    property var bar: ({
            iconSize: 12,
            iconCanvas: 16,
            iconFont: 14
        })
    property var font: ({
            family: "sans-serif",
            menuFamily: "sans-serif",
            subtitle: 14,
            body: 14,
            bodySmall: 12
        })
    property var spacing: ({
            hairline: 1
        })

    function space(value) {
        return value;
    }

    function hoverFillFor() {
        return "#18ffffff";
    }

    function normalFillFor() {
        return "#10ffffff";
    }

    function pressedFillFor() {
        return "#22ffffff";
    }
}
