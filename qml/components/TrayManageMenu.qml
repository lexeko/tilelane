pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import "../BarGeometry.js" as BarGeometry
import "../StatusLogic.js" as StatusLogic
import qs.Commons as Commons
import qs.Ui as Ui

Ui.KeyboardPanel {
    id: root

    signal pinToggled(string itemId)
    signal hideToggled(string itemId)

    property var items: []
    property var pinnedIds: []
    property var hiddenIds: []
    property real uiScale: 1

    readonly property real rowHeight: px(28)
    readonly property real listHeight: Math.min(px(320), listColumn.implicitHeight)

    function px(value) {
        return value * uiScale;
    }

    contentWidth: fittedContentWidth(Math.round(px(316)))
    contentHeight: fittedContentHeight(headerColumn.implicitHeight + (items.length > 0 ? contentColumn.spacing + listHeight : 0), Math.round(px(420)))
    padding: Commons.Style.space(10)
    gap: Commons.Style.space(7)
    focusTarget: menuFocus

    onOpenChanged: {
        if (!open)
            listFlick.contentY = 0;
    }

    component ActionPill: Rectangle {
        id: pill

        signal triggered

        property string iconText: ""
        property string labelText: ""
        property bool active: false

        implicitWidth: pillRow.implicitWidth + root.px(16)
        implicitHeight: root.px(24)
        radius: root.px(4)
        color: pillMouse.pressed ? Commons.Style.pressedFillFor(Commons.Color.menu.text, Commons.Color.accent, Commons.Color.urgent) : pillMouse.containsMouse ? Commons.Style.hoverFillFor(Commons.Color.menu.text, Commons.Color.accent, Commons.Color.urgent) : active ? Commons.Util.alpha(Commons.Color.accent, 0.16) : Commons.Util.alpha(Commons.Color.menu.text, 0.08)
        border.width: 1
        border.color: active ? Commons.Util.alpha(Commons.Color.accent, 0.55) : Commons.Util.alpha(Commons.Color.menu.text, 0.16)

        Row {
            id: pillRow

            anchors.centerIn: parent
            spacing: root.px(5)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: pill.iconText
                textFormat: Text.PlainText
                color: pill.active ? Commons.Color.accent : Commons.Color.menu.text
                font.family: Commons.Style.font.family
                font.pixelSize: Commons.Style.font.bodySmall
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: pill.labelText
                textFormat: Text.PlainText
                color: pill.active ? Commons.Color.accent : Commons.Color.menu.text
                font.family: Commons.Style.font.menuFamily
                font.pixelSize: Commons.Style.font.bodySmall
            }
        }

        MouseArea {
            id: pillMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.triggered()
        }
    }

    FocusScope {
        id: menuFocus

        anchors.fill: parent
        focus: root.open
        activeFocusOnTab: true
        Keys.onEscapePressed: root.close()

        Column {
            id: contentColumn

            anchors.fill: parent
            spacing: root.px(8)

            Column {
                id: headerColumn

                width: parent.width
                spacing: root.px(4)

                Text {
                    width: parent.width
                    text: "Tray icons"
                    textFormat: Text.PlainText
                    color: Commons.Color.menu.text
                    font.family: Commons.Style.font.menuFamily
                    font.pixelSize: Commons.Style.font.body
                    font.bold: true
                }

                Text {
                    width: parent.width
                    text: "Pinned icons stay visible. Hidden icons never show."
                    textFormat: Text.PlainText
                    color: Commons.Util.alpha(Commons.Color.menu.text, 0.72)
                    font.family: Commons.Style.font.menuFamily
                    font.pixelSize: Commons.Style.font.bodySmall
                    wrapMode: Text.WordWrap
                }

                Text {
                    visible: root.items.length === 0
                    width: parent.width
                    text: "No tray items reporting."
                    textFormat: Text.PlainText
                    color: Commons.Util.alpha(Commons.Color.menu.text, 0.6)
                    font.family: Commons.Style.font.menuFamily
                    font.pixelSize: Commons.Style.font.bodySmall
                    font.italic: true
                }
            }

            Flickable {
                id: listFlick

                visible: root.items.length > 0
                width: contentColumn.width
                height: root.listHeight
                contentWidth: width
                contentHeight: listColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                interactive: contentHeight > height

                ScrollBar.vertical: ScrollBar {
                    id: listScrollBar

                    policy: ScrollBar.AsNeeded
                }

                Column {
                    id: listColumn

                    width: listFlick.width - (listFlick.interactive ? listScrollBar.width + root.px(4) : 0)
                    spacing: root.px(6)

                    Repeater {
                        id: itemRows

                        model: root.items

                        delegate: Item {
                            id: rowRoot

                            required property var modelData
                            required property int index

                            readonly property string itemId: StatusLogic.trayItemId(modelData)
                            readonly property string displayName: StatusLogic.trayDisplayName(modelData)
                            readonly property bool isPinned: root.pinnedIds.indexOf(itemId) !== -1
                            readonly property bool isHidden: root.hiddenIds.indexOf(itemId) !== -1

                            width: listColumn.width
                            implicitHeight: root.rowHeight

                            TrayIcon {
                                id: rowIcon

                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                iconSize: root.px(16)
                                source: rowRoot.modelData.icon
                                trayItemId: rowRoot.itemId
                                trayItemLabel: String(rowRoot.modelData.tooltipTitle || rowRoot.modelData.title || "")
                                trayItemTitle: String(rowRoot.modelData.title || "")
                                applicationCatalog: root.bar ? root.bar.applicationCatalog : null
                                foreground: Commons.Color.menu.text
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: rowIcon.right
                                anchors.leftMargin: root.px(8)
                                anchors.right: hideButton.left
                                anchors.rightMargin: root.px(8)
                                text: rowRoot.displayName
                                textFormat: Text.PlainText
                                color: rowRoot.isHidden ? Commons.Util.alpha(Commons.Color.menu.text, 0.5) : Commons.Color.menu.text
                                font.family: Commons.Style.font.menuFamily
                                font.pixelSize: Commons.Style.font.bodySmall
                                elide: Text.ElideRight
                            }

                            ActionPill {
                                id: pinButton

                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: parent.right
                                iconText: "\uf08d"
                                labelText: rowRoot.isPinned ? "Unpin" : "Pin"
                                active: rowRoot.isPinned
                                onTriggered: root.pinToggled(rowRoot.itemId)
                            }

                            ActionPill {
                                id: hideButton

                                anchors.verticalCenter: parent.verticalCenter
                                anchors.right: pinButton.left
                                anchors.rightMargin: root.px(6)
                                iconText: "\uf06e"
                                labelText: rowRoot.isHidden ? "Show" : "Hide"
                                active: rowRoot.isHidden
                                onTriggered: root.hideToggled(rowRoot.itemId)
                            }
                        }
                    }
                }
            }
        }
    }
}
