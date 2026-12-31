pragma ComponentBehavior: Bound

import QtQuick
import "../StatusWidgetLogic.js" as StatusWidgetLogic

Item {
    id: root

    property var bar: null
    property var shell: null
    property var barConfig: ({})
    property var barWidgetRegistry: null
    readonly property bool canReorder: !!shell && typeof shell.mutateShellConfig === "function"
    property var sourceSlot: null
    property var activeView: null
    property var dragWindow: null
    property var dragScreen: null
    property url imageUrl: ""
    property real extent: 0
    property real dragHeight: 0
    property real offsetX: 0
    property real offsetY: 0
    property real screenX: 0
    property real screenY: 0
    property var room: null
    property var shares: ({})
    readonly property var lengths: StatusWidgetLogic.roomLengths(extent, shares)
    property string homeKey: ""
    property string startSignature: ""
    property var settleSpec: null
    property real settleProgress: 0
    readonly property bool active: sourceSlot !== null
    readonly property bool traySectionDragActive: !!sourceSlot && sourceSlot.widgetId !== "omarchy.tray"
    readonly property bool dropIntoTray: !!room && room.zone === "tray"

    visible: false

    function currentSignature() {
        return StatusWidgetLogic.layoutOrderSignature(barConfig, barWidgetRegistry ? barWidgetRegistry.widgets : ({}));
    }

    function motionDuration(duration) {
        if (bar && typeof bar.motionDuration === "function")
            return bar.motionDuration(duration);
        return duration;
    }

    function sameScreen(left, right) {
        if (!left || !right)
            return false;
        if (left === right)
            return true;
        return !!left.name && !!right.name && left.name === right.name;
    }

    function windowScreenPoint(scenePoint, window) {
        let x = scenePoint ? Number(scenePoint.x) || 0 : 0;
        let y = scenePoint ? Number(scenePoint.y) || 0 : 0;
        if (!window || !window.screen)
            return {
                x: x,
                y: y
            };
        y += Math.max(0, Number(window.screen.height || 0) - Number(window.height || 0));
        return {
            x: x,
            y: y
        };
    }

    function isActiveIn(view) {
        return active && activeView === view;
    }

    function isSource(slot) {
        return !!slot && sourceSlot === slot;
    }

    function lengthFor(view, key) {
        if (!active || activeView !== view || !key)
            return 0;
        return Number(lengths[key] || 0);
    }

    function captureGhost(slot) {
        const item = slot ? slot.widgetItem : null;
        if (!item || typeof item.grabToImage !== "function")
            return;
        const grabWidth = Math.max(1, Math.ceil(slot.widgetWidth));
        const grabHeight = Math.max(1, Math.ceil(slot.widgetHeight));
        item.grabToImage(function (result) {
            if (root.sourceSlot !== slot || !result || !result.url)
                return;
            root.imageUrl = result.url;
        }, Qt.size(grabWidth, grabHeight));
    }

    function begin(view, slot, pressX, pressY, scenePoint) {
        finishSettle();
        if (!canReorder || !view || !slot || !slot.movable)
            return false;
        if (bar) {
            if (typeof bar.clearTooltip === "function")
                bar.clearTooltip();
            if (bar.activePopout && typeof bar.activePopout.close === "function")
                bar.activePopout.close();
        }
        activeView = view;
        dragWindow = view.barWindow || null;
        dragScreen = dragWindow && dragWindow.screen ? dragWindow.screen : null;
        offsetX = Number(pressX) || 0;
        offsetY = Number(pressY) || 0;
        extent = Math.max(1, Math.ceil(slot.widgetWidth));
        dragHeight = Math.max(1, Math.ceil(slot.widgetHeight));
        imageUrl = "";
        startSignature = currentSignature();

        const home = StatusWidgetLogic.dropRoom(null, view.slotDescriptor(slot), view.barRowDescriptors(), view.trayRowDescriptors(), view.drawnKeyMap());
        room = home;
        homeKey = StatusWidgetLogic.shareKey(home);
        const initialShares = {};
        if (homeKey)
            initialShares[homeKey] = 1;
        shares = initialShares;
        sourceSlot = slot;
        captureGhost(slot);

        const initialScene = scenePoint || slot.widgetRoom.mapToItem(null, offsetX, offsetY);
        const screenPoint = windowScreenPoint(initialScene, dragWindow);
        screenX = screenPoint.x;
        screenY = screenPoint.y;
        return true;
    }

    function fadeRoom(seconds) {
        const duration = motionDuration(120);
        const step = duration > 0 ? seconds * 1000 / duration : 1;
        const target = StatusWidgetLogic.shareKey(room);
        shares = StatusWidgetLogic.fadeShares(shares, target, step);
        if (!target || shares[target] >= 1)
            roomFader.stop();
    }

    function moveRoom(drop) {
        if (!sourceSlot || !activeView)
            return;
        const next = StatusWidgetLogic.dropRoom(drop, activeView.slotDescriptor(sourceSlot), activeView.barRowDescriptors(), activeView.trayRowDescriptors(), activeView.drawnKeyMap());
        const lastKey = StatusWidgetLogic.shareKey(room);
        const nextKey = StatusWidgetLogic.shareKey(next);
        room = next;
        if (next && next.home)
            homeKey = nextKey;
        if (!next || lastKey === nextKey)
            return;
        fadeRoom(0);
        if (motionDuration(120) > 0)
            roomFader.start();
        else
            fadeRoom(1);
    }

    function update(view, slot, scenePoint) {
        if (!slot || sourceSlot !== slot || activeView !== view || !scenePoint)
            return;
        const screenPoint = windowScreenPoint(scenePoint, dragWindow);
        screenX = screenPoint.x;
        screenY = screenPoint.y;
        const drop = view.dropTargetAtScene(scenePoint, slot);
        moveRoom(drop);
    }

    function pendingMove() {
        if (!sourceSlot || !room || room.home)
            return null;
        return {
            from: {
                section: sourceSlot.section,
                index: sourceSlot.sectionIndex,
                widgetId: sourceSlot.widgetId
            },
            to: {
                section: room.targetSection,
                index: room.targetSectionIndex
            },
            signature: startSignature
        };
    }

    function finish(slot) {
        if (!slot || sourceSlot !== slot)
            return;
        const move = pendingMove();
        if (motionDuration(160) <= 0 || !dragWindow || !dragScreen) {
            land(move);
            return;
        }
        settleSpec = {
            source: slot,
            view: activeView,
            move: move,
            room: move ? room : null,
            fromX: screenX,
            fromY: screenY
        };
        settleProgress = 0;
        settleAnimation.restart();
    }

    function finishSettle() {
        const spec = settleSpec;
        if (!spec)
            return;
        settleSpec = null;
        settleAnimation.stop();
        land(spec.move);
    }

    function land(move) {
        clear();
        if (!move || !canReorder)
            return;
        if (currentSignature() !== move.signature)
            return;
        shell.mutateShellConfig(function (config) {
            StatusWidgetLogic.moveEntry(config, move);
        });
    }

    function clear() {
        sourceSlot = null;
        activeView = null;
        dragWindow = null;
        dragScreen = null;
        imageUrl = "";
        extent = 0;
        dragHeight = 0;
        offsetX = 0;
        offsetY = 0;
        screenX = 0;
        screenY = 0;
        room = null;
        shares = ({});
        homeKey = "";
        startSignature = "";
        settleSpec = null;
        settleProgress = 0;
        roomFader.stop();
        settleAnimation.stop();
    }

    onSettleProgressChanged: {
        const spec = settleSpec;
        if (!spec || !spec.view)
            return;
        const landing = spec.view.dropLandingItem(spec.source, spec.room);
        if (!landing)
            return;
        const center = windowScreenPoint(landing.mapToItem(null, landing.width / 2, landing.height / 2), dragWindow);
        const toX = center.x - extent / 2 + offsetX;
        const toY = center.y - dragHeight / 2 + offsetY;
        screenX = spec.fromX + (toX - spec.fromX) * settleProgress;
        screenY = spec.fromY + (toY - spec.fromY) * settleProgress;
    }

    onBarConfigChanged: {
        if (sourceSlot && currentSignature() !== startSignature)
            Qt.callLater(clear);
    }

    FrameAnimation {
        id: roomFader

        onTriggered: root.fadeRoom(frameTime)
    }

    NumberAnimation {
        id: settleAnimation

        target: root
        property: "settleProgress"
        from: 0
        to: 1
        duration: root.motionDuration(160)
        easing.type: Easing.OutCubic
        onFinished: root.finishSettle()
    }
}
