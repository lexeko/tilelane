import QtQuick
import qs.Commons as Commons

Rectangle {
    property real uiScale: 0

    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    width: uiScale > 0 ? Math.max(2, Math.round(3 * uiScale)) : Commons.Style.space(3)
    height: Math.min(parent.height, uiScale > 0 ? 20 * uiScale : Commons.Style.space(20))
    radius: width / 2
    color: Commons.Color.accent
}
