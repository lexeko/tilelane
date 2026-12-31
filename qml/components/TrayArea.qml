pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.SystemTray
import "../BarGeometry.js" as BarGeometry
import "../HintLogic.js" as HintLogic
import "../StatusLogic.js" as StatusLogic
import qs.Commons as Commons

Item {
    id: root

    property var bar: null
    property var settings: ({})
    property var excludedItemNames: []
    property real uiScale: 1
    property bool expanded: false
    property bool managePopupOpen: false
    property bool dragPressed: false
    property bool hasTrayWidgets: false
    property real hostedSectionWidth: 0
    property bool traySectionDragActive: false
    property bool traySectionPopoutOpen: false
    property bool trayDropInto: false
    property var activeMenu: null
    property bool activeMenuInDrawer: false
    property string draggedAppId: ""
    property bool draggedAppFromDrawer: false
    property var appDropTarget: null
    property real maximumDrawerExtent: Number.POSITIVE_INFINITY
    property int sourceRevision: 0
    readonly property alias sectionHost: sectionArea
    readonly property real chevronWidth: hasDrawer ? expandButton.width : 0
    readonly property var pinnedIds: settings && Array.isArray(settings.pinned) ? settings.pinned : []
    readonly property var hiddenIds: settings && Array.isArray(settings.hidden) ? settings.hidden : []
    readonly property var sourceItems: {
        sourceRevision;
        return SystemTray.items.values || [];
    }
    readonly property var buckets: StatusLogic.trayBuckets(sourceItems, Status.Passive, excludedItemNames, pinnedIds, hiddenIds)
    readonly property var allItems: buckets.all
    readonly property var pinnedItems: buckets.pinned
    readonly property var drawerItems: buckets.drawer
    readonly property var activeItems: drawerItems
    readonly property int itemCount: allItems.length
    readonly property int drawerCount: drawerItems.length
    readonly property int pinnedCount: pinnedItems.length
    readonly property bool hasDrawer: allItems.length > 0 || hasTrayWidgets || traySectionDragActive
    readonly property real itemGap: px(1)
    readonly property real slotWidth: px(BarGeometry.statusSlotWidth)
    readonly property real hitSize: px(32)
    readonly property bool holdOpen: (!!activeMenu && activeMenuInDrawer) || managePopupOpen || traySectionDragActive || traySectionPopoutOpen || draggedAppId !== ""
    readonly property bool drawerOpen: (expanded || holdOpen) && drawerExtent > 0
    readonly property bool trayHovered: trayHover.hovered && trayHover.point.position.x >= 0 && trayHover.point.position.x < drawerArea.width && trayHover.point.position.y >= 0 && trayHover.point.position.y < hitSize + bottomHitPadding
    readonly property real bottomHitPadding: bar ? Math.max(0, (bar.barHeight - hitSize) / 2) : 0
    readonly property real appIconsExtent: drawerCount > 0 ? drawerCount * slotWidth + (drawerCount - 1) * itemGap : 0
    readonly property real hostedSectionExtent: Math.max(0, hostedSectionWidth)
    readonly property real sectionExtent: traySectionDragActive ? Math.max(hostedSectionExtent, slotWidth) : hostedSectionExtent
    readonly property real sectionSeparatorGap: appIconsExtent > 0 && sectionExtent > 0 ? px(4) : 0
    readonly property real drawerExtent: appIconsExtent + sectionSeparatorGap + sectionExtent
    readonly property real pinnedExtent: pinnedCount > 0 ? pinnedCount * slotWidth + (pinnedCount - 1) * itemGap : 0
    property real revealProgress: drawerOpen ? 1 : 0
    readonly property real revealExtent: Math.min(drawerExtent, maximumDrawerExtent) * revealProgress

    function px(value) {
        return value * uiScale;
    }

    function persistTrayState(pinned, hidden) {
        if (!bar || !bar.shell)
            return false;
        if (typeof bar.shell.mutateShellConfig === "function") {
            let changed = false;
            const accepted = bar.shell.mutateShellConfig(function (config) {
                changed = StatusLogic.updateTraySettings(config, pinned, hidden);
            });
            return accepted === true && changed;
        }
        if (typeof bar.shell.updateEntryInline === "function")
            return bar.shell.updateEntryInline("omarchy.tray", {
                id: "omarchy.tray",
                pinned: pinned,
                hidden: hidden
            });
        return false;
    }

    function togglePin(itemId) {
        const next = StatusLogic.toggleTrayPin(pinnedIds, hiddenIds, itemId);
        return persistTrayState(next.pinned, next.hidden);
    }

    function toggleHide(itemId) {
        const next = StatusLogic.toggleTrayHide(pinnedIds, hiddenIds, itemId);
        return persistTrayState(next.pinned, next.hidden);
    }

    function close() {
        managePopupOpen = false;
        if (activeMenu)
            activeMenu.close();
    }

    function toggleManagePopup() {
        if (bar)
            bar.hideTooltip(expandButton);
        managePopupOpen = !managePopupOpen;
    }

    function updateAppDrag(itemId, fromDrawer, localPoint) {
        if (!itemId || !localPoint) {
            appDropTarget = null;
            return;
        }
        const pad = 24 * uiScale;
        const rightLimit = width + Math.max(pad * 2, 160 * uiScale);
        const x = Number(localPoint.x);
        const y = Number(localPoint.y);
        if (!isFinite(x) || !isFinite(y) || y < -pad || y > hitSize + bottomHitPadding + pad || x < -pad || x > rightLimit) {
            appDropTarget = null;
            return;
        }
        if (x < drawerArea.width) {
            appDropTarget = fromDrawer ? null : {
                kind: "unpin"
            };
            return;
        }
        let targetIndex = pinnedRepeater.count;
        let markerX = pinnedRow.x;
        for (let index = 0; index < pinnedRepeater.count; index++) {
            const item = pinnedRepeater.itemAt(index);
            if (!item)
                continue;
            const center = pinnedRow.x + item.x + item.width / 2;
            if (x < center) {
                targetIndex = index;
                markerX = pinnedRow.x + item.x;
                break;
            }
            markerX = pinnedRow.x + item.x + item.width;
        }
        if (!fromDrawer) {
            const currentIndex = pinnedIds.indexOf(itemId);
            if (currentIndex !== -1 && (targetIndex === currentIndex || targetIndex === currentIndex + 1)) {
                appDropTarget = null;
                return;
            }
        }
        appDropTarget = {
            kind: "pin",
            index: targetIndex,
            x: markerX
        };
    }

    function finishAppDrag(commit) {
        const itemId = draggedAppId;
        const target = appDropTarget;
        draggedAppId = "";
        draggedAppFromDrawer = false;
        appDropTarget = null;
        if (!commit || !itemId || !target)
            return false;
        if (target.kind === "pin") {
            const pinnedNext = StatusLogic.pinTrayItemAt(pinnedIds, hiddenIds, itemId, target.index);
            return persistTrayState(pinnedNext.pinned, pinnedNext.hidden);
        }
        if (target.kind === "unpin") {
            const unpinnedNext = StatusLogic.unpinTrayItem(pinnedIds, hiddenIds, itemId);
            return persistTrayState(unpinnedNext.pinned, unpinnedNext.hidden);
        }
        return false;
    }

    function activate(button) {
        if (button !== Qt.LeftButton && button !== Qt.RightButton)
            return false;
        toggleManagePopup();
        return true;
    }

    function forceLayout() {
        drawerAppsRow.forceLayout();
        drawerContentRow.forceLayout();
        pinnedRow.forceLayout();
    }

    function drawerDropGeometry() {
        const trayPoint = drawerArea.mapToItem(null, 0, 0);
        const drawerPoint = trayViewport.mapToItem(null, 0, 0);
        return {
            tray: {
                x: trayPoint.x,
                width: drawerArea.width
            },
            drawer: {
                x: drawerPoint.x,
                width: Math.max(trayViewport.width, sectionExtent)
            },
            chevronWidth: expandButton.width
        };
    }

    function toggle() {
        openTimer.stop();
        collapseTimer.stop();
        if (expanded && activeMenu)
            activeMenu.close();
        expanded = !expanded;
    }

    function openFirstMenu() {
        openTimer.stop();
        collapseTimer.stop();
        for (let index = 0; index < pinnedRepeater.count; index++) {
            const pinnedItem = pinnedRepeater.itemAt(index);
            if (pinnedItem && pinnedItem.openContextMenu())
                return true;
        }
        expanded = true;
        for (let index = 0; index < trayRepeater.count; index++) {
            const item = trayRepeater.itemAt(index);
            if (item && item.openContextMenu())
                return true;
        }
        return false;
    }

    visible: pinnedCount > 0 || hasDrawer
    implicitWidth: visible ? drawerArea.width + pinnedExtent : 0
    implicitHeight: hitSize
    width: implicitWidth
    height: implicitHeight

    Behavior on revealProgress {
        NumberAnimation {
            duration: root.bar && typeof root.bar.motionDuration === "function" ? root.bar.motionDuration(root.traySectionDragActive ? 180 : 600) : (root.traySectionDragActive ? 180 : 600)
            easing.type: Easing.OutCubic
        }
    }

    Connections {
        target: SystemTray.items

        function onValuesChanged() {
            root.sourceRevision++;
        }
    }

    onTrayHoveredChanged: {
        if (trayHovered) {
            collapseTimer.stop();
            if (!expanded && drawerExtent > 0)
                openTimer.restart();
        } else {
            openTimer.stop();
            collapseTimer.restart();
        }
    }

    Timer {
        id: openTimer

        interval: 200
        onTriggered: if (root.trayHovered && root.visible && root.drawerExtent > 0)
            root.expanded = true
    }

    Timer {
        id: collapseTimer

        interval: 120
        onTriggered: if (!root.holdOpen)
            root.expanded = false
    }

    component TrayAppItem: StatusControl {
        id: trayItem

        required property var modelData
        property bool inDrawer: true
        readonly property string itemId: StatusLogic.trayItemId(modelData)
        readonly property string accessibleLabel: String(modelData.tooltipTitle || modelData.title || modelData.id || "Tray application")
        bar: root.bar
        uiScale: root.uiScale
        hintText: HintLogic.tray(accessibleLabel)
        accessibleName: accessibleLabel
        accessibleDescription: modelData.hasMenu ? "Tray application; context menu available" : "Tray application"
        opened: trayMenu.open
        opacity: root.draggedAppId === itemId ? 0.45 : 1
        pressActionButtons: Qt.RightButton
        activation: function (button) {
            return triggerPress(button);
        }
        wheelAction: function (event) {
            modelData.scroll(event.angleDelta.y, false);
        }
        width: root.slotWidth
        height: root.hitSize

        function activatePrimary() {
            if (modelData.onlyMenu && modelData.hasMenu)
                trayMenu.toggle();
            else {
                if (root.activeMenu)
                    root.activeMenu.close();
                modelData.activate();
            }
        }

        function triggerPress(button) {
            if (root.bar)
                root.bar.hideTooltip(trayItem);
            if (button === Qt.RightButton) {
                if (!modelData.hasMenu)
                    return false;
                trayMenu.toggle();
                return true;
            }
            if (button === Qt.MiddleButton) {
                if (root.activeMenu)
                    root.activeMenu.close();
                modelData.secondaryActivate();
                return true;
            }
            if (button === Qt.LeftButton) {
                activatePrimary();
                return true;
            }
            return false;
        }

        function openContextMenu() {
            if (!modelData.hasMenu)
                return false;
            trayMenu.open = true;
            return true;
        }

        TrayIcon {
            anchors.centerIn: parent
            source: trayItem.modelData.icon
            trayItemId: String(trayItem.modelData.id || "")
            trayItemLabel: String(trayItem.modelData.tooltipTitle || trayItem.modelData.title || "")
            trayItemTitle: String(trayItem.modelData.title || "")
            applicationCatalog: root.bar ? root.bar.applicationCatalog : null
            iconSize: BarGeometry.statusIconSize(Commons.Style.bar.iconSize, root.uiScale, Commons.Style.fontScale, Commons.Style.barScaleWithFont)
            foreground: Commons.Color.bar.text
        }

        TrayContextMenu {
            id: trayMenu

            anchorItem: trayItem
            menu: trayItem.modelData.menu || null
            bar: root.bar
            uiScale: root.uiScale
        }

        Connections {
            target: trayMenu

            function onOpenChanged() {
                if (trayMenu.open) {
                    root.activeMenu = trayMenu;
                    root.activeMenuInDrawer = trayItem.inDrawer;
                    openTimer.stop();
                    collapseTimer.stop();
                    if (trayItem.inDrawer && root.drawerExtent > 0)
                        root.expanded = true;
                } else if (root.activeMenu === trayMenu) {
                    root.activeMenu = null;
                    root.activeMenuInDrawer = false;
                    if (!root.trayHovered)
                        collapseTimer.restart();
                }
            }
        }

        Keys.onMenuPressed: {
            trayItem.openContextMenu();
        }
        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier && modelData.hasMenu) {
                trayItem.openContextMenu();
                event.accepted = true;
            }
        }

        MouseArea {
            id: appDragHandle

            property bool dragging: false
            property bool suppressClick: false
            property real pressedX: 0
            property real pressedY: 0
            readonly property real dragThreshold: Math.max(4, Math.round(5 * root.uiScale))

            anchors.fill: parent
            anchors.bottomMargin: -root.bottomHitPadding
            z: 100
            enabled: trayItem.itemId !== "" && !!root.bar && !!root.bar.shell && (typeof root.bar.shell.mutateShellConfig === "function" || typeof root.bar.shell.updateEntryInline === "function")
            acceptedButtons: Qt.LeftButton
            hoverEnabled: false
            propagateComposedEvents: true
            preventStealing: true
            cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

            onPressed: function (mouse) {
                dragging = false;
                suppressClick = false;
                pressedX = mouse.x;
                pressedY = mouse.y;
                trayItem.dragPressed = true;
            }

            onPositionChanged: function (mouse) {
                if (!pressed || !(mouse.buttons & Qt.LeftButton))
                    return;
                if (!dragging) {
                    const distance = Math.abs(mouse.x - pressedX) + Math.abs(mouse.y - pressedY);
                    if (distance < dragThreshold)
                        return;
                    dragging = true;
                    trayItem.dragPressed = false;
                    if (root.bar)
                        root.bar.hideTooltip(trayItem);
                    if (root.activeMenu)
                        root.activeMenu.close();
                    root.draggedAppId = trayItem.itemId;
                    root.draggedAppFromDrawer = trayItem.inDrawer;
                }
                if (dragging && root.draggedAppId === trayItem.itemId)
                    root.updateAppDrag(trayItem.itemId, trayItem.inDrawer, appDragHandle.mapToItem(root, mouse.x, mouse.y));
            }

            onReleased: function (mouse) {
                const wasDragging = dragging;
                trayItem.dragPressed = false;
                dragging = false;
                if (wasDragging) {
                    suppressClick = true;
                    root.finishAppDrag(true);
                    mouse.accepted = true;
                }
            }

            onCanceled: {
                trayItem.dragPressed = false;
                const wasDragging = dragging;
                dragging = false;
                suppressClick = false;
                if (wasDragging)
                    root.finishAppDrag(false);
            }

            onClicked: function (mouse) {
                if (suppressClick) {
                    suppressClick = false;
                    mouse.accepted = true;
                    return;
                }
                if (!trayItem.triggerPress(mouse.button))
                    mouse.accepted = false;
            }

            Component.onDestruction: {
                if (dragging && root.draggedAppId === trayItem.itemId)
                    root.finishAppDrag(false);
            }
        }
    }

    Item {
        id: drawerArea

        x: 0
        width: root.hasDrawer ? expandButton.width + root.revealExtent : 0
        height: root.hitSize
        visible: root.hasDrawer

        // An ancestor observer keeps drawer tracking from covering item tooltips
        // and leaves pinned icons outside the drawer hover trigger.
        HoverHandler {
            id: trayHover

            margin: root.bottomHitPadding
            blocking: false
        }

        Rectangle {
            visible: root.trayDropInto || (!!root.appDropTarget && root.appDropTarget.kind === "unpin")
            anchors.fill: parent
            radius: root.px(4)
            color: Commons.Util.alpha(Commons.Color.accent, 0.15)
            border.width: 1
            border.color: Commons.Color.accent
        }

        Rectangle {
            id: expandButton

            x: 0
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(root.slotWidth, Math.ceil(expandIcon.controlGlyphWidth + root.px(BarGeometry.statusHorizontalPadding)))
            height: root.hitSize
            radius: root.px(4)
            color: expandMouse.pressed || root.dragPressed ? Commons.Style.pressedFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : expandMouse.containsMouse || activeFocus ? Commons.Style.hoverFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : "transparent"
            activeFocusOnTab: true
            readonly property bool tooltipHovered: expandMouse.containsMouse

            Accessible.role: Accessible.Button
            Accessible.name: "Manage tray icons"
            Accessible.onPressAction: root.toggleManagePopup()

            Rectangle {
                z: 100
                visible: root.managePopupOpen || expandButton.activeFocus
                width: Math.max(root.px(10), Math.round(parent.width * 0.55))
                height: root.px(2)
                radius: height / 2
                color: Commons.Color.accent
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
            }

            OverflowIcon {
                id: expandIcon

                anchors.centerIn: parent
                pointsLeft: !root.drawerOpen
                color: Commons.Color.bar.text
            }

            BarMouseArea {
                id: expandMouse

                bar: root.bar
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                forwardPress: function (button) {
                    if (button !== Qt.LeftButton && button !== Qt.RightButton)
                        return false;
                    root.toggleManagePopup();
                    return true;
                }

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: if (root.bar)
                    root.bar.showTooltip(expandButton, "Manage tray icons")
                onExited: if (root.bar)
                    root.bar.hideTooltip(expandButton)
                onClicked: root.toggleManagePopup()
            }

            Keys.onSpacePressed: root.toggleManagePopup()
            Keys.onReturnPressed: root.toggleManagePopup()
            Keys.onEnterPressed: root.toggleManagePopup()
        }

        Flickable {
            id: trayViewport

            x: expandButton.width
            anchors.top: parent.top
            width: root.revealExtent
            height: root.hitSize + root.bottomHitPadding
            contentWidth: root.drawerExtent
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.HorizontalFlick
            interactive: !root.traySectionDragActive && root.draggedAppId === "" && contentWidth > width

            Row {
                id: drawerContentRow

                anchors.top: parent.top
                spacing: 0

                Row {
                    id: drawerAppsRow

                    anchors.top: parent.top
                    spacing: root.itemGap

                    Repeater {
                        id: trayRepeater

                        model: root.drawerItems

                        delegate: TrayAppItem {}
                    }
                }

                Item {
                    width: root.sectionSeparatorGap
                    height: root.hitSize
                }

                Item {
                    width: root.sectionExtent
                    height: root.hitSize

                    Rectangle {
                        visible: root.traySectionDragActive && !root.trayDropInto && parent.width > 0
                        anchors.fill: parent
                        anchors.margins: Math.max(1, Math.round(root.uiScale))
                        radius: root.px(4)
                        color: "transparent"
                        border.width: 1
                        border.color: Commons.Util.alpha(Commons.Color.bar.text, 0.45)
                    }

                    Item {
                        id: sectionArea

                        anchors.top: parent.top
                        anchors.left: parent.left
                        width: childrenRect.width
                        height: root.hitSize
                    }
                }
            }
        }
    }

    Row {
        id: pinnedRow

        x: drawerArea.width
        anchors.top: parent.top
        spacing: root.itemGap

        Repeater {
            id: pinnedRepeater

            model: root.pinnedItems

            delegate: TrayAppItem {
                inDrawer: false
            }
        }
    }

    Rectangle {
        visible: !!root.appDropTarget && root.appDropTarget.kind === "pin"
        x: root.appDropTarget && root.appDropTarget.kind === "pin" ? Math.round(root.appDropTarget.x - width / 2) : 0
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(2, Math.round(root.px(2)))
        height: root.hitSize - root.px(6)
        radius: width / 2
        color: Commons.Color.accent
        z: 120
    }

    TrayManageMenu {
        id: manageMenu

        anchorItem: expandButton
        owner: root
        bar: root.bar
        open: root.managePopupOpen
        items: root.allItems
        pinnedIds: root.pinnedIds
        hiddenIds: root.hiddenIds
        uiScale: root.uiScale
        onPinToggled: function (itemId) {
            root.togglePin(itemId);
        }
        onHideToggled: function (itemId) {
            root.toggleHide(itemId);
        }
    }
}
