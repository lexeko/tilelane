pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Commons as Commons
import "../BarGeometry.js" as BarGeometry
import "../HintLogic.js" as HintLogic
import "../WorkspaceLogic.js" as WorkspaceLogic

Item {
    id: root

    required property var model
    required property var actions
    required property var applicationCatalog
    required property var pinnedApplications
    required property var bar
    required property real sectionGap
    property var workspaceModel: null
    property string screenName: ""
    property real barHeight: 44
    property real uiScale: 1
    readonly property real buttonHeight: Math.max(24 * uiScale, barHeight - 8 * uiScale)
    readonly property bool overflowing: taskArea.overflowing
    readonly property var occupiedWorkspaceIds: {
        const ids = [];
        const children = taskRow.children;
        for (let index = 0; index < children.length; index++) {
            const id = children[index].taskWorkspaceId;
            if (typeof id === "number" && id > 0 && ids.indexOf(id) === -1)
                ids.push(id);
        }
        return ids;
    }
    readonly property int activeWorkspaceId: {
        if (!workspaceModel)
            return 0;
        workspaceModel.revision;
        return workspaceModel.activeIdForMonitor(screenName);
    }
    readonly property int workspaceBlock: {
        if (!workspaceModel)
            return 0;
        workspaceModel.revision;
        workspaceModel.blocks;
        return workspaceModel.blockForMonitor(screenName);
    }
    readonly property var workspaceSlot: {
        if (!workspaceModel)
            return {
                mode: "none",
                id: 0
            };
        workspaceModel.revision;
        workspaceModel.blocks;
        return WorkspaceLogic.workspaceSlotState(occupiedWorkspaceIds, activeWorkspaceId, workspaceBlock);
    }
    readonly property string newWorkspaceMode: workspaceSlot.mode
    readonly property bool newWorkspaceActiveEmpty: newWorkspaceMode === "active-empty"
    readonly property int nextWorkspaceId: workspaceSlot.id
    readonly property string nextWorkspaceLabel: workspaceModel && nextWorkspaceId > 0 ? workspaceModel.labelForId(nextWorkspaceId) : ""
    readonly property bool newWorkspaceAvailable: nextWorkspaceId > 0 && nextWorkspaceLabel !== "" && taskArea.width >= newWorkspaceButton.width
    readonly property bool newWorkspaceOverlay: taskArea.overflowing || taskRow.implicitWidth + taskRow.spacing + newWorkspaceButton.width > taskArea.width
    readonly property color newWorkspaceBackdrop: bar && "background" in bar ? Commons.Util.alpha(bar.background, 1) : Commons.Color.bar && Commons.Color.bar.background ? Commons.Util.alpha(Commons.Color.bar.background, 1) : Commons.Color.menu && Commons.Color.menu.background ? Commons.Util.alpha(Commons.Color.menu.background, 1) : "transparent"
    readonly property bool activeEmptyShown: newWorkspaceActiveEmpty && newWorkspaceAvailable && !pinDragging && draggedGroup === 0
    readonly property bool createWorkspaceShown: newWorkspaceMode === "create" && newWorkspaceAvailable && !pinDragging && draggedGroup === 0 && !(bar && bar.activePopout) && (laneHover.hovered || newWorkspaceButton.activeFocus)
    readonly property bool newWorkspaceShown: activeEmptyShown || createWorkspaceShown
    readonly property Item newWorkspaceControl: newWorkspaceActiveEmpty ? activeEmptyButton : newWorkspaceButton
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

    // A group takes the target's slot (occupied group or unoccupied gap). Mark
    // its far edge when moving right and its near edge when moving left, even
    // for multi-window groups.
    function dropAt(x) {
        const slots = [];
        const gapStride = root.px(26) + taskRow.spacing;
        for (let i = 0; i < taskRepeater.count; i++) {
            const item = taskRepeater.itemAt(i);
            if (!item)
                continue;
            const gaps = item.leadingGapIds || [];
            for (let g = 0; g < gaps.length; g++) {
                const start = item.x + g * gapStride;
                slots.push({
                    id: gaps[g],
                    start: start,
                    end: start + root.px(26)
                });
            }
            if (item.workspaceLabel) {
                slots.push({
                    id: item.taskWorkspaceId,
                    start: item.x + item.leadingGapReserve,
                    end: item.x + item.width
                });
            } else if (slots.length > 0 && slots[slots.length - 1].id === item.taskWorkspaceId) {
                slots[slots.length - 1].end = item.x + item.width;
            }
        }
        let source = null;
        let target = null;
        for (let i = 0; i < slots.length; i++) {
            const slot = slots[i];
            if (slot.id === draggedGroup)
                source = slot;
            if (!target || slot.start <= x)
                target = slot;
        }
        if (!source || !target || source === target)
            return null;
        return {
            id: target.id,
            x: source.start < target.start ? target.end : target.start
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

    function workspaceShortcut(label) {
        if (!bar || !label || typeof bar.shortcut !== "function")
            return "";
        return bar.shortcut("Switch to workspace " + label);
    }

    function activateWorkspace(id) {
        if (id <= 0 || !workspaceModel)
            return false;
        if (bar && bar.activePopout && typeof bar.activePopout.close === "function")
            bar.activePopout.close();
        return workspaceModel.activate(id, screenName);
    }

    function activateGapWorkspace(id, activeEmpty, target) {
        if (id <= 0 || !workspaceModel)
            return false;
        if (bar && target)
            bar.hideTooltip(target);
        if (activeEmpty) {
            if (bar && typeof bar.toggleStartMenu === "function")
                return bar.toggleStartMenu(screenName);
            return false;
        }
        return activateWorkspace(id);
    }

    onCreateWorkspaceShownChanged: {
        createOpacityAnimation.stop();
        if (!createWorkspaceShown && newWorkspaceMode !== "create") {
            newWorkspaceButton.opacity = 0;
            return;
        }
        const duration = bar && typeof bar.motionDuration === "function" ? bar.motionDuration(120) : 120;
        if (duration <= 0) {
            newWorkspaceButton.opacity = createWorkspaceShown ? 1 : 0;
            return;
        }
        createOpacityAnimation.to = createWorkspaceShown ? 1 : 0;
        createOpacityAnimation.duration = duration;
        createOpacityAnimation.start();
    }

    function activateNewWorkspace() {
        if (nextWorkspaceId <= 0 || !workspaceModel)
            return false;
        if (bar) {
            bar.hideTooltip(newWorkspaceButton);
            bar.hideTooltip(activeEmptyButton);
        }
        if (newWorkspaceActiveEmpty) {
            if (bar && typeof bar.toggleStartMenu === "function")
                return bar.toggleStartMenu(screenName);
            return false;
        }
        if (newWorkspaceButton.focus)
            newWorkspaceButton.focus = false;
        if (bar && bar.activePopout && typeof bar.activePopout.close === "function")
            bar.activePopout.close();
        return workspaceModel.activate(nextWorkspaceId, screenName);
    }

    clip: true

    HoverHandler {
        id: laneHover
    }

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
                            readonly property var leadingGapIds: workspaceLabel !== "" && root.workspaceModel && !root.pinDragging ? WorkspaceLogic.leadingGapWorkspaceIds(root.occupiedWorkspaceIds, taskWorkspaceId, root.workspaceBlock) : []
                            readonly property real leadingGapReserve: leadingGapIds.length > 0 ? leadingGapIds.length * (root.px(26) + taskRow.spacing) : 0
                            readonly property real preferredWidth: Math.min(root.px(224), taskButton.implicitWidth + handle.width)

                            function openContextMenu() {
                                return taskButton.openContextMenu();
                            }

                            width: Math.min(preferredWidth, root.taskWidthCap) + leadingGapReserve
                            height: taskButton.implicitHeight
                            opacity: root.draggedGroup && root.draggedGroup === taskWorkspaceId ? 0.55 : 1

                            Row {
                                id: leadingGapRow

                                visible: taskDelegate.leadingGapIds.length > 0
                                x: 0
                                height: parent.height
                                spacing: taskRow.spacing

                                Repeater {
                                    model: taskDelegate.leadingGapIds

                                    Rectangle {
                                        id: leadingGapButton

                                        required property int modelData
                                        readonly property string gapLabel: root.workspaceModel ? root.workspaceModel.labelForId(modelData) : ""
                                        readonly property bool gapActive: modelData > 0 && modelData === root.activeWorkspaceId
                                        readonly property bool tooltipHovered: leadingGapPointer.containsMouse && !leadingGapPointer.pressed
                                        readonly property bool barHovered: (laneHover.hovered || root.draggedGroup > 0) && !(root.bar && root.bar.activePopout)
                                        readonly property string hintText: gapLabel === "" ? "" : gapActive ? "Open Start on workspace " + gapLabel : HintLogic.withShortcut("Open workspace " + gapLabel, root.workspaceShortcut(gapLabel))

                                        objectName: "gapWorkspaceButton-" + modelData
                                        width: root.px(26)
                                        height: root.buttonHeight
                                        radius: root.px(4)
                                        color: gapActive ? Commons.Style.selectedAccentFill : "transparent"
                                        border.color: Commons.Color.accent
                                        border.width: activeFocus ? Math.max(1, Math.round(root.px(1))) : 0
                                        activeFocusOnTab: leadingGapRow.visible || activeFocus

                                        onActiveFocusChanged: {
                                            if (activeFocus && !leadingGapRow.visible)
                                                focus = false;
                                        }

                                        Accessible.role: Accessible.Button
                                        Accessible.name: hintText
                                        Accessible.description: gapActive ? "Active empty workspace" : "Empty workspace"
                                        Accessible.onPressAction: root.activateGapWorkspace(modelData, gapActive, leadingGapButton)

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: parent.radius
                                            color: leadingGapPointer.pressed ? Commons.Style.pressedFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : leadingGapPointer.containsMouse || leadingGapButton.activeFocus ? (leadingGapButton.gapActive ? Commons.Style.hoverFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : Commons.Style.selectedAccentFill) : "transparent"
                                        }

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: root.px(20)
                                            height: width
                                            radius: root.px(3)
                                            color: "transparent"
                                            border.color: leadingGapPointer.containsMouse || leadingGapPointer.pressed || leadingGapButton.activeFocus ? Commons.Color.accent : Commons.Util.alpha(Commons.Color.bar.text, 0.42)
                                            border.width: !leadingGapButton.gapActive && (leadingGapPointer.containsMouse || leadingGapPointer.pressed || leadingGapButton.activeFocus || leadingGapButton.barHovered) ? Math.max(1, Math.round(root.px(1))) : 0

                                            Text {
                                                anchors.centerIn: parent
                                                text: leadingGapButton.gapLabel
                                                textFormat: Text.PlainText
                                                color: leadingGapButton.gapActive || leadingGapPointer.containsMouse || leadingGapPointer.pressed || leadingGapButton.activeFocus ? Commons.Color.accent : leadingGapButton.barHovered ? Commons.Util.alpha(Commons.Color.bar.text, 0.78) : Commons.Util.alpha(Commons.Color.bar.text, 0.34)
                                                font.family: Commons.Style.font.family
                                                font.pixelSize: Commons.Style.font.body
                                                font.weight: leadingGapButton.gapActive ? Font.DemiBold : Font.Medium
                                            }
                                        }

                                        Rectangle {
                                            visible: leadingGapButton.gapActive
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.bottom: parent.bottom
                                            width: parent.width - root.px(10)
                                            height: root.px(2)
                                            radius: height / 2
                                            color: Commons.Color.accent
                                        }

                                        BarMouseArea {
                                            id: leadingGapPointer

                                            bar: root.bar
                                            forwardPress: function (button) {
                                                if (button !== Qt.LeftButton)
                                                    return false;
                                                return root.activateGapWorkspace(leadingGapButton.modelData, leadingGapButton.gapActive, leadingGapButton);
                                            }

                                            anchors.fill: parent
                                            enabled: leadingGapRow.visible && root.draggedGroup === 0
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: if (root.bar && leadingGapButton.hintText !== "")
                                                root.bar.showTooltip(leadingGapButton, leadingGapButton.hintText, 550)
                                            onExited: if (root.bar)
                                                root.bar.hideTooltip(leadingGapButton)
                                            onClicked: root.activateGapWorkspace(leadingGapButton.modelData, leadingGapButton.gapActive, leadingGapButton)
                                        }

                                        Keys.onSpacePressed: root.activateGapWorkspace(modelData, gapActive, leadingGapButton)
                                        Keys.onReturnPressed: root.activateGapWorkspace(modelData, gapActive, leadingGapButton)
                                        Keys.onEnterPressed: root.activateGapWorkspace(modelData, gapActive, leadingGapButton)
                                    }
                                }
                            }

                            Rectangle {
                                id: handle

                                objectName: taskDelegate.workspaceLabel !== "" ? "workspaceHandle-" + taskDelegate.taskWorkspaceId : ""
                                readonly property bool tooltipHovered: pointer.containsMouse && !pointer.pressed
                                readonly property bool currentWorkspace: root.activeWorkspaceId > 0 && taskDelegate.taskWorkspaceId === root.activeWorkspaceId
                                readonly property string hintText: taskDelegate.workspaceLabel !== "" ? HintLogic.withShortcut("Workspace " + taskDelegate.workspaceLabel, root.workspaceShortcut(taskDelegate.workspaceLabel)) + "\nDrag to reorder" : ""
                                x: taskDelegate.leadingGapReserve
                                visible: taskDelegate.workspaceLabel !== ""
                                width: visible ? root.px(26) : 0
                                height: parent.height
                                radius: root.px(4)
                                color: pointer.pressed ? Commons.Style.pressedFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : pointer.containsMouse || activeFocus ? Commons.Style.selectedAccentFill : "transparent"
                                border.color: Commons.Color.accent
                                border.width: activeFocus ? Math.max(1, Math.round(root.px(1))) : 0
                                activeFocusOnTab: visible
                                Accessible.role: Accessible.Button
                                Accessible.name: "Workspace " + taskDelegate.workspaceLabel
                                Accessible.description: "Switch to workspace or drag to reorder"
                                Accessible.onPressAction: root.activateWorkspace(taskDelegate.taskWorkspaceId)

                                Text {
                                    anchors.centerIn: parent
                                    text: taskDelegate.workspaceLabel
                                    textFormat: Text.PlainText
                                    color: pointer.containsMouse || pointer.pressed || handle.activeFocus || handle.currentWorkspace ? Commons.Color.accent : Commons.Color.bar.text
                                    font.family: Commons.Style.font.family
                                    font.pixelSize: Commons.Style.font.body
                                    font.weight: handle.currentWorkspace ? Font.DemiBold : Font.Medium

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: root.bar && typeof root.bar.motionDuration === "function" ? root.bar.motionDuration(120) : 120
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                }

                                BarMouseArea {
                                    id: pointer

                                    property real pressX
                                    bar: root.bar
                                    forwardPress: function (button) {
                                        if (button !== Qt.LeftButton)
                                            return false;
                                        if (root.bar)
                                            root.bar.hideTooltip(handle);
                                        return root.activateWorkspace(taskDelegate.taskWorkspaceId);
                                    }

                                    anchors.fill: parent
                                    enabled: handle.visible
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton
                                    preventStealing: true
                                    cursorShape: pressed && root.draggedGroup > 0 ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                    onEntered: if (root.bar && handle.hintText !== "")
                                        root.bar.showTooltip(handle, handle.hintText, 550)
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
                                        const wasDragged = root.draggedGroup > 0;
                                        root.dragPoint = mapToItem(taskArea, event.x, event.y);
                                        root.finishDrag(true);
                                        if (!wasDragged && containsMouse)
                                            root.activateWorkspace(taskDelegate.taskWorkspaceId);
                                    }
                                    onCanceled: root.finishDrag(false)
                                    Component.onDestruction: if (pressed)
                                        root.finishDrag(false)
                                }

                                Keys.onSpacePressed: root.activateWorkspace(taskDelegate.taskWorkspaceId)
                                Keys.onReturnPressed: root.activateWorkspace(taskDelegate.taskWorkspaceId)
                                Keys.onEnterPressed: root.activateWorkspace(taskDelegate.taskWorkspaceId)
                            }

                            TaskButton {
                                id: taskButton

                                anchors.fill: parent
                                anchors.leftMargin: taskDelegate.leadingGapReserve + handle.width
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

            Rectangle {
                id: activeEmptyButton

                objectName: "activeEmptyWorkspaceButton"
                readonly property bool tooltipHovered: activeEmptyPointer.containsMouse && !activeEmptyPointer.pressed
                readonly property string hintText: root.nextWorkspaceLabel !== "" ? "Open Start on workspace " + root.nextWorkspaceLabel : ""

                x: root.newWorkspaceOverlay ? (taskArea.overflowing ? Math.max(0, moreTasksButton.x - width - root.px(4)) : Math.max(0, taskArea.width - width)) : taskRow.implicitWidth + taskRow.spacing
                anchors.verticalCenter: parent.verticalCenter
                width: root.px(26)
                height: root.buttonHeight
                radius: root.px(4)
                z: 5
                visible: root.activeEmptyShown
                color: root.newWorkspaceOverlay ? root.newWorkspaceBackdrop : "transparent"
                border.color: Commons.Color.accent
                border.width: activeFocus ? Math.max(1, Math.round(root.px(1))) : 0
                activeFocusOnTab: visible || activeFocus

                onActiveFocusChanged: {
                    if (activeFocus && !visible)
                        focus = false;
                }

                Accessible.role: Accessible.Button
                Accessible.name: hintText
                Accessible.description: "Active empty workspace"
                Accessible.onPressAction: root.activateNewWorkspace()

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Commons.Style.selectedAccentFill
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: activeEmptyPointer.pressed ? Commons.Style.pressedFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : activeEmptyPointer.containsMouse || activeEmptyButton.activeFocus ? Commons.Style.hoverFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : "transparent"
                }

                Text {
                    anchors.centerIn: parent
                    text: root.nextWorkspaceLabel
                    textFormat: Text.PlainText
                    color: Commons.Color.accent
                    font.family: Commons.Style.font.family
                    font.pixelSize: Commons.Style.font.body
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: parent.width - root.px(10)
                    height: root.px(2)
                    radius: height / 2
                    color: Commons.Color.accent
                }

                BarMouseArea {
                    id: activeEmptyPointer

                    bar: root.bar
                    forwardPress: function (button) {
                        if (button !== Qt.LeftButton)
                            return false;
                        return root.activateNewWorkspace();
                    }

                    anchors.fill: parent
                    enabled: activeEmptyButton.visible
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onEntered: if (root.bar && activeEmptyButton.hintText !== "")
                        root.bar.showTooltip(activeEmptyButton, activeEmptyButton.hintText, 550)
                    onExited: if (root.bar)
                        root.bar.hideTooltip(activeEmptyButton)
                    onClicked: root.activateNewWorkspace()
                }

                Keys.onSpacePressed: root.activateNewWorkspace()
                Keys.onReturnPressed: root.activateNewWorkspace()
                Keys.onEnterPressed: root.activateNewWorkspace()
            }

            Rectangle {
                id: newWorkspaceButton

                objectName: "newWorkspaceButton"
                readonly property bool tooltipHovered: newWorkspacePointer.containsMouse && !newWorkspacePointer.pressed
                readonly property string hintText: root.nextWorkspaceLabel === "" ? "" : HintLogic.withShortcut("Open workspace " + root.nextWorkspaceLabel, root.workspaceShortcut(root.nextWorkspaceLabel))

                x: root.newWorkspaceOverlay ? (taskArea.overflowing ? Math.max(0, moreTasksButton.x - width - root.px(4)) : Math.max(0, taskArea.width - width)) : taskRow.implicitWidth + taskRow.spacing
                anchors.verticalCenter: parent.verticalCenter
                width: root.px(26)
                height: root.buttonHeight
                radius: root.px(4)
                z: 5
                opacity: 0
                visible: root.newWorkspaceMode === "create" && opacity > 0.01
                color: root.newWorkspaceOverlay ? root.newWorkspaceBackdrop : "transparent"
                border.color: Commons.Color.accent
                border.width: activeFocus ? Math.max(1, Math.round(root.px(1))) : 0
                activeFocusOnTab: (root.newWorkspaceMode === "create" && root.newWorkspaceAvailable) || activeFocus

                onActiveFocusChanged: {
                    if (activeFocus && !(root.newWorkspaceMode === "create" && root.newWorkspaceAvailable))
                        focus = false;
                }

                Accessible.role: Accessible.Button
                Accessible.name: hintText
                Accessible.description: "New workspace"
                Accessible.onPressAction: root.activateNewWorkspace()

                NumberAnimation {
                    id: createOpacityAnimation

                    target: newWorkspaceButton
                    property: "opacity"
                    easing.type: Easing.OutCubic
                }

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: newWorkspacePointer.pressed ? Commons.Style.pressedFillFor(Commons.Color.bar.text, Commons.Color.accent, Commons.Color.urgent) : newWorkspacePointer.containsMouse || newWorkspaceButton.activeFocus ? Commons.Style.selectedAccentFill : "transparent"
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: root.px(20)
                    height: width
                    radius: root.px(3)
                    color: "transparent"
                    border.color: newWorkspacePointer.containsMouse || newWorkspacePointer.pressed || newWorkspaceButton.activeFocus ? Commons.Color.accent : Commons.Util.alpha(Commons.Color.bar.text, 0.42)
                    border.width: Math.max(1, Math.round(root.px(1)))

                    Text {
                        anchors.centerIn: parent
                        text: root.nextWorkspaceLabel
                        textFormat: Text.PlainText
                        color: newWorkspacePointer.containsMouse || newWorkspacePointer.pressed || newWorkspaceButton.activeFocus ? Commons.Color.accent : Commons.Util.alpha(Commons.Color.bar.text, 0.78)
                        font.family: Commons.Style.font.family
                        font.pixelSize: Commons.Style.font.body
                        font.weight: Font.Medium
                    }
                }

                BarMouseArea {
                    id: newWorkspacePointer

                    bar: root.bar
                    forwardPress: function (button) {
                        if (button !== Qt.LeftButton)
                            return false;
                        return root.activateNewWorkspace();
                    }

                    anchors.fill: parent
                    enabled: root.createWorkspaceShown
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onEntered: if (root.bar && newWorkspaceButton.hintText !== "")
                        root.bar.showTooltip(newWorkspaceButton, newWorkspaceButton.hintText, 550)
                    onExited: if (root.bar)
                        root.bar.hideTooltip(newWorkspaceButton)
                    onClicked: root.activateNewWorkspace()
                }

                Keys.onSpacePressed: root.activateNewWorkspace()
                Keys.onReturnPressed: root.activateNewWorkspace()
                Keys.onEnterPressed: root.activateNewWorkspace()
            }
        }
    }
}
