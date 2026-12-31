pragma ComponentBehavior: Bound

import QtQuick
import qs.Commons as Commons
import "../StatusWidgetLogic.js" as StatusWidgetLogic
import "../models"

Item {
    id: root

    property var bar: null
    property var barWindow: null
    property var barWidgetRegistry: null
    property var barConfig: ({})
    property var dragController: bar && "statusDrag" in bar ? bar.statusDrag : null
    property string screenName: ""
    property real uiScale: 1
    property real rightHitPadding: 0
    property bool compact: false
    property int itemRevision: 0
    property var spacerMap: ({})
    readonly property var tray: itemFor("omarchy.tray")
    readonly property var clock: itemFor("omarchy.clock")
    readonly property var dropbox: itemFor("omarchy.dropbox")
    readonly property bool excludeDropbox: !!dropbox && dropbox.available
    readonly property bool traySectionPopoutOpen: {
        itemRevision;
        for (let index = 0; index < traySlots.count; index++) {
            const slot = traySlots.itemAt(index);
            if (slot && slot.widget.panelOpened)
                return true;
        }
        return false;
    }
    readonly property bool hasVisibleTrayWidgets: widgetModel.trayModel.count > 0
    readonly property bool dragActiveHere: !!dragController && dragController.isActiveIn(root)
    readonly property bool traySectionDragHere: dragActiveHere && dragController.traySectionDragActive
    readonly property bool trayDropIntoHere: traySectionDragHere && dragController.dropIntoTray
    readonly property int visibleControlCount: {
        itemRevision;
        let count = 0;
        for (let index = 0; index < slots.count; index++) {
            const slot = slots.itemAt(index);
            if (slot && slot.widget.width > 0 && slot.widgetId !== "omarchy.tray")
                count++;
        }
        return count;
    }

    function registerSpacer(key, item) {
        if (!key || !item)
            return;
        spacerMap[key] = item;
    }

    function unregisterSpacer(key, item) {
        if (key && spacerMap[key] === item)
            delete spacerMap[key];
    }

    function slotFor(id) {
        itemRevision;
        for (let index = 0; index < slots.count; index++) {
            const slot = slots.itemAt(index);
            if (slot && slot.widgetId === id)
                return slot.widget;
        }
        for (let index = 0; index < traySlots.count; index++) {
            const slot = traySlots.itemAt(index);
            if (slot && slot.widgetId === id)
                return slot.widget;
        }
        return null;
    }

    function itemFor(id) {
        const slot = slotFor(id);
        return slot ? slot.item : null;
    }

    function activateTarget(id, button) {
        const slot = slotFor(id);
        return !!slot && slot.visible && slot.width > 0 && slot.activate(button);
    }

    function targetState(id) {
        const slot = slotFor(id);
        return slot ? slot.nativeState() : {
            present: false,
            configured: false,
            visible: false
        };
    }

    function widgetState() {
        const result = [];
        for (let index = 0; index < slots.count; index++) {
            const slot = slots.itemAt(index);
            if (slot)
                result.push({
                    id: slot.widgetId,
                    section: slot.section,
                    state: slot.widget.nativeState()
                });
        }
        for (let index = 0; index < traySlots.count; index++) {
            const slot = traySlots.itemAt(index);
            if (slot)
                result.push({
                    id: slot.widgetId,
                    section: slot.section,
                    state: slot.widget.nativeState()
                });
        }
        return result;
    }

    function slotDescriptor(slot) {
        return {
            key: slot.widgetKey,
            widgetId: slot.widgetId,
            zone: slot.zone,
            groupName: slot.groupName,
            section: slot.section,
            sectionIndex: slot.sectionIndex
        };
    }

    function barRowDescriptors() {
        const rows = [];
        for (let index = 0; index < widgetModel.model.count; index++) {
            const entry = widgetModel.model.get(index);
            rows.push({
                key: entry.key,
                widgetId: entry.widgetId,
                groupName: entry.groupName,
                section: entry.section,
                sectionIndex: entry.sectionIndex
            });
        }
        return rows;
    }

    function trayRowDescriptors() {
        const rows = [];
        for (let index = 0; index < widgetModel.trayModel.count; index++) {
            const entry = widgetModel.trayModel.get(index);
            rows.push({
                key: entry.key,
                widgetId: entry.widgetId,
                groupName: "tray",
                section: "tray",
                sectionIndex: entry.sectionIndex
            });
        }
        return rows;
    }

    function drawnKeyMap() {
        const drawn = {};
        for (let index = 0; index < slots.count; index++) {
            const slot = slots.itemAt(index);
            if (slot && slot.widget.width > 0)
                drawn[slot.widgetKey] = true;
        }
        for (let index = 0; index < traySlots.count; index++) {
            const slot = traySlots.itemAt(index);
            if (slot && slot.widget.width > 0)
                drawn[slot.widgetKey] = true;
        }
        return drawn;
    }

    function forceLayoutNow() {
        for (let index = 0; index < traySlots.count; index++) {
            const traySlot = traySlots.itemAt(index);
            if (traySlot && typeof traySlot.forceLayout === "function")
                traySlot.forceLayout();
        }
        traySectionRow.forceLayout();
        if (root.tray && typeof root.tray.forceLayout === "function")
            root.tray.forceLayout();
        for (let index = 0; index < slots.count; index++) {
            const slot = slots.itemAt(index);
            if (slot && typeof slot.forceLayout === "function")
                slot.forceLayout();
        }
        statusRow.forceLayout();
    }

    function dropTargetAtScene(scenePoint, sourceSlot) {
        if (!scenePoint || !sourceSlot)
            return null;
        forceLayoutNow();
        const origin = root.mapToItem(null, 0, 0);
        const barH = root.bar && root.bar.barHeight > 0 ? root.bar.barHeight : Math.max(root.height, 44 * root.uiScale);
        const pad = 24 * root.uiScale;
        if (scenePoint.y < origin.y - pad || scenePoint.y > origin.y + Math.max(root.height, barH) + pad || scenePoint.x < origin.x - pad || scenePoint.x > origin.x + root.width + root.rightHitPadding + pad)
            return null;

        if (sourceSlot.widgetId !== "omarchy.tray" && root.tray && root.tray.visible && root.tray.width > 0 && typeof root.tray.drawerDropGeometry === "function") {
            const geom = root.tray.drawerDropGeometry();
            const trayZone = StatusWidgetLogic.trayDropZone(geom.drawer, geom.tray, geom.chevronWidth);
            const trayCandidates = [];
            for (let index = 0; index < traySlots.count; index++) {
                const slot = traySlots.itemAt(index);
                if (!slot || !slot.movable || slot.widget.width <= 0)
                    continue;
                const point = slot.widgetRoom.mapToItem(null, 0, 0);
                trayCandidates.push({
                    slot: slot,
                    key: slot.widgetKey,
                    zone: "tray",
                    groupName: "tray",
                    section: slot.section,
                    sectionIndex: slot.sectionIndex,
                    x: point.x,
                    width: slot.widgetRoom.width
                });
            }
            const trayTarget = StatusWidgetLogic.trayDropTarget(trayCandidates, trayZone, scenePoint.x, sourceSlot.widgetKey);
            if (trayTarget)
                return trayTarget;
        }

        const barCandidates = [];
        for (let index = 0; index < slots.count; index++) {
            const slot = slots.itemAt(index);
            if (!slot || !slot.movable || slot.widget.width <= 0)
                continue;
            const point = slot.widgetRoom.mapToItem(null, 0, 0);
            barCandidates.push({
                slot: slot,
                key: slot.widgetKey,
                zone: "bar",
                groupName: slot.groupName,
                section: slot.section,
                sectionIndex: slot.sectionIndex,
                x: point.x,
                width: slot.widgetRoom.width
            });
        }
        return StatusWidgetLogic.nearestDropTarget(barCandidates, scenePoint.x, sourceSlot.widgetKey);
    }

    function dropLandingItem(sourceSlot, room) {
        if (!sourceSlot)
            return null;
        if (!room || room.home)
            return sourceSlot.widgetRoom;
        const key = StatusWidgetLogic.shareKey(room);
        return key && spacerMap[key] ? spacerMap[key] : sourceSlot.widgetRoom;
    }

    implicitWidth: statusRow.implicitWidth
    implicitHeight: statusRow.implicitHeight

    StatusWidgetModel {
        id: widgetModel
        config: root.barConfig
        registry: root.barWidgetRegistry
    }

    component RoomOutline: Rectangle {
        anchors.fill: parent
        anchors.margins: Math.max(1, Math.round(root.uiScale))
        radius: Math.min(root.uiScale * 4, Math.min(width, height) / 2)
        color: "transparent"
        border.width: 1
        border.color: Commons.Util.alpha(Commons.Color.bar.text, 0.34)
    }

    component DragSpacer: Item {
        id: spacer

        property string placeKey: ""
        property string registeredKey: ""
        readonly property real length: root.dragController && placeKey !== "" && placeKey !== root.dragController.homeKey ? root.dragController.lengthFor(root, placeKey) : 0
        readonly property real ghostWidth: root.dragController ? root.dragController.extent : 0
        readonly property real ghostHeight: root.dragController ? root.dragController.dragHeight : root.uiScale * 32

        function syncRegistration() {
            if (registeredKey === placeKey)
                return;
            if (registeredKey)
                root.unregisterSpacer(registeredKey, spacer);
            registeredKey = placeKey;
            if (registeredKey)
                root.registerSpacer(registeredKey, spacer);
        }

        visible: length > 0
        width: length
        height: ghostHeight
        clip: true

        onPlaceKeyChanged: syncRegistration()
        Component.onCompleted: syncRegistration()
        Component.onDestruction: if (registeredKey)
            root.unregisterSpacer(registeredKey, spacer)

        RoomOutline {}

        Image {
            anchors.centerIn: parent
            width: spacer.ghostWidth
            height: spacer.ghostHeight
            source: root.dragController ? root.dragController.imageUrl : ""
            fillMode: Image.Stretch
            smooth: true
            opacity: 0.22
        }
    }

    component SlotDragHandle: MouseArea {
        id: handle

        required property var slotItem
        property real rightPadding: 0
        property bool dragging: false
        property bool suppressClick: false
        property real pressedX: 0
        property real pressedY: 0
        readonly property real dragThreshold: Math.max(4, Math.round(5 * root.uiScale))
        readonly property real bottomPadding: root.bar && parent ? Math.max(0, (root.bar.barHeight - parent.height) / 2) : 0

        x: 0
        y: 0
        width: slotItem.widgetId === "omarchy.tray" && slotItem.widgetItem && "chevronWidth" in slotItem.widgetItem ? slotItem.widgetItem.chevronWidth : (parent ? parent.width + rightPadding : 0)
        height: parent ? parent.height + bottomPadding : 0
        z: 100
        enabled: slotItem.movable && !!root.dragController && root.dragController.canReorder && slotItem.widgetWidth > 0 && slotItem.widgetHeight > 0
        acceptedButtons: Qt.LeftButton
        hoverEnabled: false
        propagateComposedEvents: true
        preventStealing: true
        cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        function clearPressState() {
            slotItem.dragPressed = false;
            slotItem.widget.setHeldButton(Qt.NoButton);
        }

        onPressed: function (mouse) {
            dragging = false;
            suppressClick = false;
            pressedX = mouse.x;
            pressedY = mouse.y;
            slotItem.dragPressed = true;
            slotItem.widget.setHeldButton(mouse.button);
            if (root.dragController)
                root.dragController.finishSettle();
        }

        onPositionChanged: function (mouse) {
            if (!pressed || !(mouse.buttons & Qt.LeftButton) || !root.dragController)
                return;
            if (!dragging) {
                const distance = Math.abs(mouse.x - pressedX) + Math.abs(mouse.y - pressedY);
                if (distance < dragThreshold)
                    return;
                const startScene = handle.mapToItem(null, pressedX, pressedY);
                if (!root.dragController.begin(root, slotItem, pressedX, pressedY, startScene))
                    return;
                dragging = true;
                clearPressState();
            }
            if (dragging && root.dragController.isSource(slotItem))
                root.dragController.update(root, slotItem, handle.mapToItem(null, mouse.x, mouse.y));
        }

        onReleased: function (mouse) {
            const wasDragging = dragging;
            clearPressState();
            dragging = false;
            if (wasDragging) {
                suppressClick = true;
                if (root.dragController && root.dragController.isSource(slotItem))
                    root.dragController.finish(slotItem);
                mouse.accepted = true;
            }
        }

        onCanceled: {
            const wasDragging = dragging;
            clearPressState();
            dragging = false;
            suppressClick = false;
            if (wasDragging && root.dragController && root.dragController.isSource(slotItem))
                root.dragController.clear();
        }

        onClicked: function (mouse) {
            if (suppressClick) {
                suppressClick = false;
                mouse.accepted = true;
                return;
            }
            if (!slotItem.widget.activate(mouse.button))
                mouse.accepted = false;
        }

        Component.onDestruction: {
            if (root.dragController && root.dragController.isSource(slotItem))
                Qt.callLater(root.dragController.clear);
        }
    }

    Item {
        id: traySectionPark
        visible: false
        width: 0
        height: 0
    }

    Row {
        id: traySectionRow

        parent: root.tray && root.tray.sectionHost ? root.tray.sectionHost : traySectionPark
        visible: parent !== traySectionPark
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        spacing: 0

        Repeater {
            id: traySlots
            model: widgetModel.trayModel
            onItemAdded: root.itemRevision++
            onItemRemoved: root.itemRevision++

            delegate: Row {
                id: traySlot

                required property int index
                required property string key
                required property string widgetId
                required property string section
                required property int sectionIndex
                required property string groupName
                required property string presentation
                required property bool movable
                required property string settingsJson
                readonly property string widgetKey: key
                readonly property string zone: "tray"
                property alias widget: trayWidget
                property alias widgetRoom: trayWidgetRoom
                readonly property var widgetItem: trayWidget.item
                readonly property real widgetWidth: trayWidget.width
                readonly property real widgetHeight: trayWidget.height
                readonly property bool dragSource: !!root.dragController && root.dragController.isSource(traySlot)
                readonly property real alongLength: dragSource ? root.dragController.lengthFor(root, root.dragController.homeKey) : trayWidget.width
                property bool dragPressed: false

                height: trayWidget.height
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                DragSpacer {
                    anchors.verticalCenter: parent.verticalCenter
                    placeKey: "tray:" + traySlot.index
                }

                Item {
                    id: trayWidgetRoom

                    anchors.verticalCenter: parent.verticalCenter
                    width: traySlot.alongLength
                    height: trayWidget.height
                    clip: traySlot.dragSource

                    RoomOutline {
                        visible: traySlot.dragSource && parent.width > 0
                    }

                    StatusWidgetSlot {
                        id: trayWidget

                        anchors.centerIn: parent
                        opacity: traySlot.dragSource ? 0.22 : 1
                        widgetId: traySlot.widgetId
                        presentation: traySlot.presentation
                        settings: JSON.parse(traySlot.settingsJson)
                        registry: root.barWidgetRegistry
                        bar: root.bar
                        uiScale: root.uiScale
                        screenName: root.screenName
                        compact: root.compact
                        excludeDropbox: root.excludeDropbox
                        dragPressed: traySlot.dragPressed
                        onItemChanged: root.itemRevision++
                    }

                    SlotDragHandle {
                        slotItem: traySlot
                    }
                }
            }
        }

        DragSpacer {
            anchors.verticalCenter: parent.verticalCenter
            placeKey: "tray:" + traySlots.count
        }
    }

    Row {
        id: statusRow
        anchors.fill: parent
        spacing: 0

        Repeater {
            id: slots
            model: widgetModel.model
            onItemAdded: root.itemRevision++
            onItemRemoved: root.itemRevision++

            delegate: Row {
                id: slot

                required property int index
                required property string key
                required property string widgetId
                required property string section
                required property int sectionIndex
                required property string groupName
                required property string presentation
                required property bool movable
                required property string settingsJson
                readonly property string widgetKey: key
                readonly property string zone: "bar"
                property alias widget: widget
                property alias widgetRoom: barWidgetRoom
                readonly property var widgetItem: widget.item
                readonly property real widgetWidth: widget.width
                readonly property real widgetHeight: widget.height
                readonly property bool dragSource: !!root.dragController && root.dragController.isSource(slot)
                readonly property real alongLength: dragSource ? root.dragController.lengthFor(root, root.dragController.homeKey) : widget.width
                property bool dragPressed: false
                readonly property string previousGroupEndKey: {
                    widgetModel.revision;
                    if (index === 0)
                        return groupName === "clock" ? "bar:controls:0" : "";
                    const previous = widgetModel.model.get(index - 1);
                    if (!previous || previous.groupName === groupName)
                        return "";
                    return "bar:" + previous.groupName + ":" + index;
                }
                readonly property real groupGap: {
                    widgetModel.revision;
                    root.itemRevision;
                    if (widget.width <= 0)
                        return 0;
                    for (let previous = index - 1; previous >= 0; previous--) {
                        const sibling = slots.itemAt(previous);
                        if (sibling && sibling.widget.width > 0)
                            return sibling.groupName !== groupName ? root.uiScale * 18 : 0;
                    }
                    return 0;
                }
                readonly property bool lastVisible: {
                    root.itemRevision;
                    for (let next = index + 1; next < slots.count; next++) {
                        const sibling = slots.itemAt(next);
                        if (sibling && sibling.widget.width > 0)
                            return false;
                    }
                    return true;
                }

                height: widget.height
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                DragSpacer {
                    anchors.verticalCenter: parent.verticalCenter
                    placeKey: slot.previousGroupEndKey
                }

                Item {
                    width: slot.groupGap
                    height: slot.height
                }

                DragSpacer {
                    anchors.verticalCenter: parent.verticalCenter
                    placeKey: slot.movable ? ("bar:" + slot.groupName + ":" + slot.index) : ""
                }

                Item {
                    id: barWidgetRoom

                    anchors.verticalCenter: parent.verticalCenter
                    width: slot.alongLength
                    height: widget.height
                    clip: slot.dragSource

                    RoomOutline {
                        visible: slot.dragSource && parent.width > 0
                    }

                    StatusWidgetSlot {
                        id: widget

                        anchors.centerIn: parent
                        opacity: slot.dragSource ? 0.22 : 1
                        widgetId: slot.widgetId
                        presentation: slot.presentation
                        settings: JSON.parse(slot.settingsJson)
                        registry: root.barWidgetRegistry
                        bar: root.bar
                        uiScale: root.uiScale
                        screenName: root.screenName
                        compact: root.compact
                        excludeDropbox: root.excludeDropbox
                        dragPressed: slot.dragPressed
                        hasTrayWidgets: slot.widgetId === "omarchy.tray" ? root.hasVisibleTrayWidgets : false
                        hostedSectionWidth: slot.widgetId === "omarchy.tray" ? traySectionRow.implicitWidth : 0
                        traySectionDragActive: slot.widgetId === "omarchy.tray" ? root.traySectionDragHere : false
                        traySectionPopoutOpen: slot.widgetId === "omarchy.tray" ? root.traySectionPopoutOpen : false
                        trayDropInto: slot.widgetId === "omarchy.tray" ? root.trayDropIntoHere : false
                        rightHitPadding: slot.lastVisible ? root.rightHitPadding : 0
                        onItemChanged: root.itemRevision++
                    }

                    SlotDragHandle {
                        slotItem: slot
                        rightPadding: slot.lastVisible ? root.rightHitPadding : 0
                    }
                }
            }
        }

        DragSpacer {
            anchors.verticalCenter: parent.verticalCenter
            placeKey: {
                widgetModel.revision;
                if (widgetModel.model.count === 0)
                    return "bar:controls:0";
                const last = widgetModel.model.get(widgetModel.model.count - 1);
                if (!last || last.groupName === "clock")
                    return "";
                return "bar:" + last.groupName + ":" + widgetModel.model.count;
            }
        }
    }
}
