pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Commons as Commons
import "../BarGeometry.js" as BarGeometry

Item {
    id: root

    required property var model
    required property var actions
    required property var applicationCatalog
    required property var pinnedApplications
    required property var bar
    required property real sectionGap
    property string screenName: ""
    property real barHeight: 44
    property real uiScale: 1
    readonly property real buttonHeight: Math.max(24 * uiScale, barHeight - 8 * uiScale)
    readonly property bool overflowing: taskArea.overflowing
    // Observe both delegate lifetime and title/font measurements. Assigned
    // widths never feed back into these natural widths.
    readonly property var preferredWidths: {
        const widths = [];
        const children = taskRow.children;
        for (let index = 0; index < children.length; index++) {
            if (typeof children[index].preferredWidth === "number")
                widths.push(children[index].preferredWidth);
        }
        return widths;
    }
    readonly property real taskWidthCap: BarGeometry.taskWidthCap(preferredWidths, taskArea.width, taskRow.spacing, px(105))
    property Item pendingReveal: null
    signal groupMoved(int source, int target)
    property int draggedGroup: 0
    property point dragPoint
    readonly property bool draggingInside: draggedGroup > 0 && dragPoint.y >= 0 && dragPoint.y <= taskArea.height && dragPoint.x >= 0 && dragPoint.x <= taskArea.width
    readonly property var drop: draggingInside ? dropAt(dragPoint.x - taskViewport.x + taskViewport.contentX) : null
    property string draggedPinId: ""
    property int draggedPinIndex: -1
    property real draggedPinPressX: 0
    property point pinDragPoint
    readonly property real pinItemWidth: px(32)
    readonly property real pinStride: pinItemWidth + pinRow.spacing
    readonly property real pinBottomPadding: Math.max(0, (barHeight - pinItemWidth) / 2)
    readonly property bool pinReorderable: !!pinnedApplications && Array.isArray(pinnedApplications.pins) && pinnedApplications.pins.length > 1 && (!("loaded" in pinnedApplications) || pinnedApplications.loaded) && (typeof pinnedApplications.moveTo === "function" || typeof pinnedApplications.move === "function")
    readonly property bool pinDragging: draggedPinId !== "" && draggedPinIndex >= 0 && draggedPinIndex < pinRepeater.count
    readonly property bool pinDragInside: pinDragging && BarGeometry.pinDropInside(pinDragPoint.x, pinDragPoint.y, pinRow.width, pinRow.height, pinBottomPadding, px(24))
    readonly property int pinDropTarget: pinDragInside ? BarGeometry.pinDropIndex(pinDragPoint.x - draggedPinPressX + pinItemWidth / 2, pinItemWidth, pinRow.spacing, pinRepeater.count) : -1
    readonly property int pinShiftDuration: bar && typeof bar.motionDuration === "function" ? bar.motionDuration(120) : 120

    function startPinDrag(desktopId, index, pressX, point) {
        if (!pinReorderable || !desktopId || index < 0 || index >= pinRepeater.count)
            return false;
        draggedPinId = String(desktopId);
        draggedPinIndex = index;
        draggedPinPressX = Number(pressX) || 0;
        pinDragPoint = point;
        return true;
    }

    function updatePinDrag(desktopId, point) {
        if (!pinDragging || draggedPinId !== String(desktopId || ""))
            return;
        pinDragPoint = point;
    }

    function cancelPinDrag() {
        draggedPinId = "";
        draggedPinIndex = -1;
        draggedPinPressX = 0;
    }

    function finishPinDrag(desktopId, commit) {
        if (!pinDragging || draggedPinId !== String(desktopId || ""))
            return false;
        const id = draggedPinId;
        const from = draggedPinIndex;
        const target = pinDropTarget;
        cancelPinDrag();
        if (!commit || target < 0 || target === from || !pinnedApplications)
            return false;
        if (typeof pinnedApplications.moveTo === "function")
            return pinnedApplications.moveTo(id, target);
        if (typeof pinnedApplications.move === "function")
            return pinnedApplications.move(id, target - from);
        return false;
    }

    function pinLauncherFor(desktopId) {
        const expected = String(desktopId || "");
        for (let index = 0; index < pinRepeater.count; index++) {
            const item = pinRepeater.itemAt(index);
            if (item && item.desktopId === expected)
                return item;
        }
        return null;
    }

    function forcePinLayout() {
        pinRow.forceLayout();
    }

    // A group takes the target's slot. Mark its far edge when moving right
    // and its near edge when moving left, even for multi-window groups.
    function dropAt(x) {
        let source = null;
        let target = null;
        let end = 0;
        for (let i = 0; i < taskRepeater.count; i++) {
            const item = taskRepeater.itemAt(i);
            if (!item)
                continue;
            if (item.workspaceLabel && item.taskWorkspaceId === draggedGroup)
                source = item;
            if (item.workspaceLabel && (!target || item.x <= x))
                target = item;
            if (target && item.taskWorkspaceId === target.taskWorkspaceId)
                end = item.x + item.width;
        }
        if (!source || !target || source === target)
            return null;
        return {
            id: target.taskWorkspaceId,
            x: source.x < target.x ? end : target.x
        };
    }

    function finishDrag(commit) {
        const source = draggedGroup;
        const target = drop;
        draggedGroup = 0;
        if (commit && target)
            groupMoved(source, target.id);
    }

    function px(value) {
        return value * uiScale;
    }

    function revealNewTask() {
        const item = pendingReveal;
        pendingReveal = null;
        if (!item)
            return;
        // Repeater additions precede Row positioning and overflow-button layout.
        taskRow.forceLayout();
        taskViewport.cancelFlick();
        taskViewport.contentX = BarGeometry.taskRevealOffset(taskViewport.contentX, item.x, item.width, taskViewport.contentWidth, taskViewport.width, px(24));
    }

    function sizingState() {
        const tasks = [];
        for (let index = 0; index < taskRepeater.count; index++) {
            const item = taskRepeater.itemAt(index);
            if (item)
                tasks.push({
                    address: item.address,
                    width: item.width,
                    preferred: item.preferredWidth
                });
        }
        return {
            availableWidth: taskArea.width,
            viewportWidth: taskViewport.width,
            contentWidth: taskRow.implicitWidth,
            scrollOffset: taskViewport.contentX,
            overflow: overflowing,
            cap: taskWidthCap,
            tasks: tasks
        };
    }

    function openContextMenu(address) {
        const expected = String(address || "");
        for (let index = 0; index < taskRepeater.count; index++) {
            const delegate = taskRepeater.itemAt(index);
            if (delegate && delegate.address === expected)
                return delegate.openContextMenu();
        }
        return false;
    }

    clip: true

    Connections {
        target: root.pinnedApplications

        function onPinsChanged() {
            if (root.draggedPinId !== "")
                root.cancelPinDrag();
        }
    }

    Rectangle {
        id: pinDropSlot

        visible: root.pinDragging && root.pinDropTarget >= 0
        x: pinRow.x + root.pinDropTarget * root.pinStride
        anchors.verticalCenter: parent.verticalCenter
        width: root.pinItemWidth
        height: root.pinItemWidth
        radius: root.px(4)
        color: "transparent"
        border.width: Math.max(1, Math.round(root.uiScale))
        border.color: Commons.Util.alpha(Commons.Color.bar.text, 0.34)
    }

    Rectangle {
        visible: laneRow.spacing > 0
        x: Math.round(pinRow.width + laneRow.spacing / 2)
        anchors.verticalCenter: parent.verticalCenter
        width: Commons.Style.spacing.hairline
        height: root.px(20)
        color: Commons.Util.alpha(Commons.Color.bar.text, 0.28)
    }

    Row {
        id: laneRow

        anchors.fill: parent
        spacing: pinRow.visible && taskRow.implicitWidth > 0 ? root.sectionGap : 0

        Row {
            id: pinRow

            anchors.verticalCenter: parent.verticalCenter
            width: implicitWidth
            height: implicitHeight
            visible: pinRepeater.count > 0
            spacing: root.px(2)

            Repeater {
                id: pinRepeater

                model: root.pinnedApplications.pins

                PinnedLauncher {
                    required property string modelData
                    required property int index

                    desktopId: modelData
                    uiScale: root.uiScale
                    applicationCatalog: root.applicationCatalog
                    pinnedApplications: root.pinnedApplications
                    bar: root.bar
                    dragEnabled: root.pinReorderable
                    dragContainer: pinRow
                    dragActive: root.pinDragging
                    dragSource: root.pinDragging && root.draggedPinId === modelData
                    dragOutside: dragSource && !root.pinDragInside
                    dragOffsetX: dragSource && root.pinDragInside ? BarGeometry.pinDraggedOffset(root.pinDragPoint.x, root.draggedPinPressX, x, width, pinRow.width) : 0
                    dragShiftX: root.pinDragging && !dragSource ? BarGeometry.pinShiftOffset(index, root.draggedPinIndex, root.pinDropTarget, root.pinStride) : 0
                    dragShiftDuration: root.pinShiftDuration
                    onDragStarted: function (pressX, point) {
                        root.startPinDrag(modelData, index, pressX, point);
                    }
                    onDragMoved: function (point) {
                        root.updatePinDrag(modelData, point);
                    }
                    onDragFinished: function (commit) {
                        root.finishPinDrag(modelData, commit);
                    }
                }
            }
        }

        Item {
            id: taskArea

            readonly property bool overflowing: BarGeometry.taskOverflowing(taskRow.implicitWidth, width)

            function maximumScroll() {
                return BarGeometry.taskMaximumScroll(taskViewport.contentWidth, taskViewport.width);
            }

            function clampScroll() {
                taskViewport.contentX = BarGeometry.taskScrollOffset(taskViewport.contentX, 0, taskViewport.contentWidth, taskViewport.width);
            }

            function scrollBy(amount) {
                taskViewport.contentX = BarGeometry.taskScrollOffset(taskViewport.contentX, amount, taskViewport.contentWidth, taskViewport.width);
            }

            width: Math.max(0, laneRow.width - pinRow.width - laneRow.spacing)
            height: root.height

            onOverflowingChanged: {
                if (!overflowing)
                    taskViewport.contentX = 0;
                else
                    clampScroll();
            }
            onWidthChanged: clampScroll()

            Timer {
                readonly property int direction: !root.draggingInside || !taskArea.overflowing ? 0 : root.dragPoint.x < taskViewport.x + root.px(16) && earlierTasksButton.enabled ? -1 : root.dragPoint.x > taskViewport.x + taskViewport.width - root.px(16) && moreTasksButton.enabled ? 1 : 0
                running: direction !== 0
                interval: 30
                repeat: true
                onTriggered: taskArea.scrollBy(direction * root.px(10))
            }

            Flickable {
                id: taskViewport

                objectName: "taskViewport"
                anchors.fill: parent
                anchors.leftMargin: taskArea.overflowing ? earlierTasksButton.width : 0
                anchors.rightMargin: taskArea.overflowing ? moreTasksButton.width : 0
                contentWidth: taskRow.implicitWidth
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                interactive: taskArea.overflowing && !root.draggedGroup
                layer.enabled: taskArea.overflowing
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: taskFadeMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }

                onContentWidthChanged: taskArea.clampScroll()

                Row {
                    id: taskRow

                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.px(4)

                    Repeater {
                        id: taskRepeater

                        model: root.model

                        onItemAdded: function (index, item) {
                            root.pendingReveal = item;
                            Qt.callLater(root.revealNewTask);
                        }

                        Item {
                            id: taskDelegate

                            required property string workspaceLabel
                            required property int taskWorkspaceId
                            required property string address
                            required property string title
                            required property string appId
                            required property string desktopId
                            required property string iconName
                            required property bool active
                            required property bool urgent
                            required property bool minimized
                            required property bool fullscreen
                            required property bool maximized
                            required property bool floating
                            readonly property real preferredWidth: Math.min(root.px(224), taskButton.implicitWidth + handle.width)

                            function openContextMenu() {
                                return taskButton.openContextMenu();
                            }

                            width: Math.min(preferredWidth, root.taskWidthCap)
                            height: taskButton.implicitHeight
                            opacity: root.draggedGroup && root.draggedGroup === taskWorkspaceId ? 0.55 : 1

                            Rectangle {
                                id: handle

                                readonly property bool tooltipHovered: pointer.containsMouse && !pointer.pressed
                                visible: taskDelegate.workspaceLabel !== ""
                                width: visible ? root.px(26) : 0
                                height: parent.height
                                radius: root.px(4)
                                color: pointer.containsMouse || pointer.pressed ? Commons.Style.selectedAccentFill : "transparent"
                                Accessible.role: Accessible.StaticText
                                Accessible.name: "Workspace " + taskDelegate.workspaceLabel

                                Text {
                                    anchors.centerIn: parent
                                    text: taskDelegate.workspaceLabel
                                    textFormat: Text.PlainText
                                    color: pointer.containsMouse || pointer.pressed ? Commons.Color.accent : Commons.Color.bar.text
                                    font.family: Commons.Style.font.family
                                    font.pixelSize: Commons.Style.font.body
                                    font.weight: Font.Medium
                                }

                                MouseArea {
                                    id: pointer

                                    property real pressX
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    onEntered: if (root.bar)
                                        root.bar.showTooltip(handle, "Drag to renumber workspaces", 550)
                                    onExited: if (root.bar)
                                        root.bar.hideTooltip(handle)
                                    onPressed: function (event) {
                                        if (root.bar)
                                            root.bar.hideTooltip(handle);
                                        taskViewport.cancelFlick();
                                        pressX = mapToItem(taskArea, event.x, event.y).x;
                                    }
                                    onPositionChanged: function (event) {
                                        if (!pressed)
                                            return;
                                        root.dragPoint = mapToItem(taskArea, event.x, event.y);
                                        if (!root.draggedGroup && Math.abs(root.dragPoint.x - pressX) >= Qt.styleHints.startDragDistance)
                                            root.draggedGroup = taskDelegate.taskWorkspaceId;
                                    }
                                    onReleased: function (event) {
                                        root.dragPoint = mapToItem(taskArea, event.x, event.y);
                                        root.finishDrag(true);
                                    }
                                    onCanceled: root.finishDrag(false)
                                    Component.onDestruction: if (pressed)
                                        root.finishDrag(false)
                                }
                            }

                            TaskButton {
                                id: taskButton

                                anchors.fill: parent
                                anchors.leftMargin: handle.width
                                windowAddress: taskDelegate.address
                                title: taskDelegate.title
                                appId: taskDelegate.appId
                                desktopId: taskDelegate.desktopId
                                iconName: taskDelegate.iconName
                                windowActive: taskDelegate.active
                                urgent: taskDelegate.urgent
                                minimized: taskDelegate.minimized
                                fullscreen: taskDelegate.fullscreen
                                maximized: taskDelegate.maximized
                                floating: taskDelegate.floating
                                uiScale: root.uiScale
                                buttonHeight: root.buttonHeight
                                actions: root.actions
                                applicationCatalog: root.applicationCatalog
                                pinnedApplications: root.pinnedApplications
                                bar: root.bar
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: !!root.drop
                x: root.drop ? Math.max(taskViewport.x, Math.min(taskViewport.x + taskViewport.width - width, taskViewport.x + root.drop.x - taskViewport.contentX - width / 2)) : 0
                anchors.verticalCenter: parent.verticalCenter
                width: root.px(2)
                height: root.buttonHeight
                color: Commons.Color.accent
            }

            Rectangle {
                id: taskFadeMask

                readonly property real fadeFraction: Math.min(0.5, root.px(24) / Math.max(1, width))

                width: taskViewport.width
                height: taskViewport.height
                visible: false
                layer.enabled: taskArea.overflowing
                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop {
                        position: 0
                        color: earlierTasksButton.enabled ? "transparent" : "white"
                    }

                    GradientStop {
                        position: taskFadeMask.fadeFraction
                        color: "white"
                    }

                    GradientStop {
                        position: 1 - taskFadeMask.fadeFraction
                        color: "white"
                    }

                    GradientStop {
                        position: 1
                        color: moreTasksButton.enabled ? "transparent" : "white"
                    }
                }
            }

            TaskScrollButton {
                id: earlierTasksButton

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                visible: taskArea.overflowing
                enabled: taskViewport.contentX > 0.5
                pointsLeft: true
                buttonHeight: root.buttonHeight
                hintText: "Earlier tasks"
                uiScale: root.uiScale
                bar: root.bar
                onClicked: taskArea.scrollBy(-Math.min(root.px(180), Math.max(root.px(90), taskViewport.width * 0.55)))
            }

            TaskScrollButton {
                id: moreTasksButton

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: taskArea.overflowing
                enabled: taskViewport.contentX < taskArea.maximumScroll() - 0.5
                buttonHeight: root.buttonHeight
                hintText: "More tasks"
                uiScale: root.uiScale
                bar: root.bar
                onClicked: taskArea.scrollBy(Math.min(root.px(180), Math.max(root.px(90), taskViewport.width * 0.55)))
            }
        }
    }
}
