pragma Singleton

import QtQuick

QtObject {
    property color selectedAccentFill: "#334488ff"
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

    function pressedFillFor() {
        return "#22ffffff";
    }
}
