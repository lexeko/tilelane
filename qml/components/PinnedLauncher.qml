pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../HintLogic.js" as HintLogic
import qs.Commons as Commons

Rectangle {
    id: root

    required property string desktopId
    required property var applicationCatalog
    required property var pinnedApplications
    property var bar: null
    property real uiScale: 1
    property bool launching: false
    property bool controlOnPress: false
    property bool dragEnabled: false
    property Item dragContainer: null
    property bool dragActive: false
    property bool dragSource: false
    property bool dragOutside: false
    property real dragOffsetX: 0
    property real dragShiftX: 0
    property int dragShiftDuration: 0
    signal dragStarted(real pressX, point point)
    signal dragMoved(point point)
    signal dragFinished(bool commit)
    readonly property int applicationIndexRevision: applicationCatalog ? applicationCatalog.indexRevision : 0
    readonly property var entry: {
        applicationIndexRevision;
        return applicationCatalog ? applicationCatalog.presentationForId(desktopId) : null;
    }
    readonly property string label: String(entry ? entry.name || desktopId : desktopId)
    readonly property string iconName: String(entry ? entry.icon || "" : "") || "application-x-executable"
    readonly property string iconSource: applicationCatalog.iconSource(iconName)
    readonly property bool tooltipHovered: pointer.containsMouse && !pointer.dragging && !dragActive
    readonly property string hintText: HintLogic.application(label, bar ? bar.shortcut(label) : "")

    function px(value) {
        return value * uiScale;
    }

    function launch(floating) {
        if (!applicationCatalog.launch(desktopId, floating === true))
            return;
        launching = true;
        launchFeedback.restart();
    }

    function launchFromPointer(modifiers) {
        if (!applicationCatalog.launchFromPointer(desktopId, modifiers))
            return;
        launching = true;
        launchFeedback.restart();
    }

    function triggerPress(button) {
        if (bar)
            bar.hideTooltip(root);
        if (button === Qt.RightButton) {
            contextMenu.open = !contextMenu.open;
            return true;
        }
        if (button === Qt.LeftButton) {
            if (bar && bar.activePopout && typeof bar.activePopout.close === "function")
                bar.activePopout.close();
            launchFromPointer(controlOnPress ? Qt.ControlModifier : Qt.NoModifier);
            controlOnPress = false;
            return true;
        }
        controlOnPress = false;
        return false;
    }

    width: px(32)
    height: px(32)
    z: dragSource ? 10 : 0
    radius: px(4)
    color: dragSource && !dragOutside ? Commons.Style.hoverFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : !dragActive && pointer.pressed ? Commons.Style.pressedFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : (!dragActive && pointer.containsMouse) || contextMenu.open || activeFocus ? Commons.Style.hoverFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : launching ? Commons.Style.selectedAccentFill : "transparent"
    border.color: activeFocus ? Commons.Color.accent : Commons.Util.alpha(Commons.Color.bar.text, 0.35)
    border.width: activeFocus || (dragSource && !dragOutside) ? Math.max(1, Math.round(px(1))) : 0
    opacity: dragSource && dragOutside ? 0.45 : entry ? 1 : 0.58
    activeFocusOnTab: true

    transform: Translate {
        x: root.dragSource ? root.dragOffsetX : root.dragShiftX

        Behavior on x {
            enabled: !root.dragSource && root.dragActive && root.dragShiftDuration > 0

            NumberAnimation {
                duration: root.dragShiftDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    Accessible.role: Accessible.Button
    Accessible.name: entry ? "Launch " + label : "Missing pinned application " + label
    Accessible.description: entry ? "Pinned application" : "Pinned application is unavailable"
    Accessible.onPressAction: launch()

    Component.onCompleted: {
        if (bar && typeof bar.registerClickTarget === "function")
            bar.registerClickTarget(root);
    }
    Component.onDestruction: {
        if (pointer.dragging)
            root.dragFinished(false);
        if (bar && typeof bar.unregisterClickTarget === "function")
            bar.unregisterClickTarget(root);
    }

    Image {
        id: iconImage

        anchors.centerIn: parent
        width: root.px(20)
        height: width
        source: root.iconSource
        sourceSize.width: width * Screen.devicePixelRatio
        sourceSize.height: height * Screen.devicePixelRatio
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        retainWhileLoading: true
    }

    Text {
        anchors.centerIn: parent
        visible: root.iconSource === "" || iconImage.status === Image.Error
        text: root.label.slice(0, 1).toUpperCase()
        textFormat: Text.PlainText
        color: Commons.Color.bar.text
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.body
    }

    Timer {
        id: launchFeedback

        interval: 2200
        onTriggered: root.launching = false
    }

    Rectangle {
        visible: contextMenu.open || root.launching
        width: Math.max(root.px(10), Math.round(parent.width * 0.55))
        height: root.px(2)
        radius: height / 2
        color: Commons.Color.accent
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
    }

    TaskContextMenu {
        id: contextMenu

        anchorItem: root
        desktopId: root.desktopId
        launcherOnly: true
        applicationCatalog: root.applicationCatalog
        pinnedApplications: root.pinnedApplications
        bar: root.bar
    }

    BarMouseArea {
        id: pointer

        property bool dragging: false
        property bool suppressClick: false
        property real pressLocalX: 0
        property real pressLocalY: 0
        property real pressOffsetX: 0
        readonly property real dragThreshold: Math.max(4, Math.round(5 * root.uiScale))

        bar: root.bar
        forwardPress: function (button) {
            return root.triggerPress(button);
        }

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        preventStealing: root.dragEnabled
        cursorShape: dragging ? Qt.ClosedHandCursor : root.entry ? Qt.PointingHandCursor : Qt.ArrowCursor

        onEntered: if (root.bar && !root.dragActive)
            root.bar.showTooltip(root, root.hintText, 550)
        onExited: if (root.bar)
            root.bar.hideTooltip(root)
        onPressed: function (event) {
            dragging = false;
            suppressClick = false;
            root.controlOnPress = event.button === Qt.LeftButton && (event.modifiers & Qt.ControlModifier) !== 0;
            if (event.button === Qt.LeftButton) {
                pressLocalX = event.x;
                pressLocalY = event.y;
                pressOffsetX = pointer.mapToItem(root, event.x, event.y).x;
            }
        }
        onPositionChanged: function (event) {
            if (!pressed || !(event.buttons & Qt.LeftButton) || !root.dragEnabled || !root.dragContainer)
                return;
            if (!dragging) {
                const distance = Math.abs(event.x - pressLocalX) + Math.abs(event.y - pressLocalY);
                if (distance < dragThreshold)
                    return;
                dragging = true;
                root.controlOnPress = false;
                if (root.bar) {
                    root.bar.hideTooltip(root);
                    if (root.bar.activePopout && typeof root.bar.activePopout.close === "function")
                        root.bar.activePopout.close();
                }
                contextMenu.open = false;
                root.dragStarted(pressOffsetX, pointer.mapToItem(root.dragContainer, event.x, event.y));
                return;
            }
            root.dragMoved(pointer.mapToItem(root.dragContainer, event.x, event.y));
        }
        onReleased: function (event) {
            if (!dragging)
                return;
            if (root.dragContainer)
                root.dragMoved(pointer.mapToItem(root.dragContainer, event.x, event.y));
            dragging = false;
            suppressClick = true;
            root.controlOnPress = false;
            root.dragFinished(true);
        }
        onCanceled: {
            root.controlOnPress = false;
            const wasDragging = dragging;
            dragging = false;
            suppressClick = false;
            if (wasDragging)
                root.dragFinished(false);
        }
        onClicked: function (event) {
            if (suppressClick) {
                suppressClick = false;
                return;
            }
            root.controlOnPress = root.controlOnPress || (event.modifiers & Qt.ControlModifier) !== 0;
            root.triggerPress(event.button);
        }
    }

    Keys.onSpacePressed: launch()
    Keys.onReturnPressed: launch()
    Keys.onEnterPressed: launch()
    Keys.onMenuPressed: contextMenu.open = !contextMenu.open
}
