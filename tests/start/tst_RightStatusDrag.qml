import QtQuick
import QtTest
import Quickshell.Services.SystemTray
import "../../qml/components"
import "../../qml/models"
import "../../qml/StatusWidgetLogic.js" as Logic

TestCase {
    id: testCase

    name: "RightStatusDrag"
    when: windowShown
    visible: true
    width: 600
    height: 160

    property var activations: []
    property int mutations: 0
    property var currentConfig: ({})

    QtObject {
        id: fakeShell

        function mutateShellConfig(mutator) {
            const copy = JSON.parse(JSON.stringify({
                bar: testCase.currentConfig
            }));
            mutator(copy);
            testCase.mutations++;
            testCase.currentConfig = copy.bar;
            return true;
        }
    }

    QtObject {
        id: fakeBar

        property var shell: fakeShell
        property var applicationCatalog: null
        property real barHeight: 44
        property real statusIconSize: 12
        property real statusIconCanvas: 16
        property color accentColor: "#4488ff"
        property color statusHoverFill: "#18ffffff"
        property color statusPressedFill: "#22ffffff"
        property var activePopout: null
        property var statusDrag: dragController
        property bool reducedMotion: true

        function motionDuration(duration) {
            return reducedMotion ? 0 : duration;
        }
        function showTooltip(target, text) {
        }
        function hideTooltip(target) {
        }
        function clearTooltip() {
        }
        function requestPopout(owner) {
            activePopout = owner;
        }
        function releasePopout(owner) {
            if (activePopout === owner)
                activePopout = null;
        }
        function registerClickTarget(target) {
        }
        function unregisterClickTarget(target) {
        }
        function registerHostedWidget(item, name) {
        }
        function unregisterHostedWidget(item) {
        }
        function registerWidgetHost(host) {
        }
        function unregisterWidgetHost(host) {
        }
        function widgetScreenName(host) {
            return "DP-1";
        }
    }

    StatusDragController {
        id: dragController

        bar: fakeBar
        shell: fakeShell
        barConfig: testCase.currentConfig
        barWidgetRegistry: registry
    }

    Component {
        id: mockWidgetComponent

        Item {
            property var bar: null
            property string moduleName: ""
            property var settings: ({})
            property bool opened: false

            implicitWidth: 28
            implicitHeight: 32

            function triggerPress(button) {
                testCase.activations = testCase.activations.concat([
                    {
                        id: moduleName,
                        button: button
                    }
                ]);
            }

            Rectangle {
                anchors.fill: parent
                color: "#224466"
            }
        }
    }

    QtObject {
        id: registry

        property var widgets: ({})
    }

    Item {
        id: barSurface

        x: 0
        y: 100
        width: 600
        height: 44

        RightStatus {
            id: rightStatus

            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            bar: fakeBar
            barWidgetRegistry: registry
            barConfig: testCase.currentConfig
            dragController: dragController
            screenName: "DP-1"
            uiScale: 1
            rightHitPadding: 8
        }
    }

    function baseConfig() {
        return {
            id: "io.github.lexeko.tilelane",
            layout: {
                left: [
                    {
                        id: "omarchy.menu"
                    },
                    {
                        id: "omarchy.workspaces"
                    }
                ],
                centerBegin: [],
                center: [
                    {
                        id: "omarchy.indicators"
                    },
                    {
                        id: "omarchy.clock",
                        format: "h:mm AP"
                    }
                ],
                centerEnd: [
                    {
                        id: "test.info",
                        units: "metric"
                    }
                ],
                right: [
                    {
                        id: "omarchy.tray",
                        pinned: ["discord"]
                    },
                    {
                        id: "test.first",
                        customSetting: 1
                    },
                    {
                        id: "test.second",
                        customSetting: 2
                    }
                ],
                tray: []
            }
        };
    }

    function init() {
        dragController.clear();
        SystemTray.items.values = [];
        if (rightStatus.tray) {
            rightStatus.tray.expanded = false;
            rightStatus.tray.managePopupOpen = false;
        }
        activations = [];
        mutations = 0;
        registry.widgets = {
            "omarchy.menu": {
                metadata: {}
            },
            "omarchy.workspaces": {
                metadata: {}
            },
            "omarchy.indicators": {
                metadata: {}
            },
            "omarchy.clock": {
                metadata: {}
            },
            "omarchy.tray": {
                metadata: {}
            },
            "test.first": {
                component: mockWidgetComponent,
                metadata: {
                    displayName: "First"
                }
            },
            "test.second": {
                component: mockWidgetComponent,
                metadata: {
                    displayName: "Second"
                }
            },
            "test.info": {
                component: mockWidgetComponent,
                metadata: {
                    displayName: "Info"
                }
            }
        };
        currentConfig = baseConfig();
        tryVerify(function () {
            rightStatus.forceLayoutNow();
            const first = rightStatus.slotFor("test.first");
            const second = rightStatus.slotFor("test.second");
            const info = rightStatus.slotFor("test.info");
            const clock = rightStatus.slotFor("omarchy.clock");
            if (!first || first.width <= 0 || !second || second.width <= 0 || !info || info.width <= 0 || !clock || clock.width <= 0)
                return false;
            const fx = first.mapToItem(testCase, 0, 0).x;
            const sx = second.mapToItem(testCase, 0, 0).x;
            const ix = info.mapToItem(testCase, 0, 0).x;
            const cx = clock.mapToItem(testCase, 0, 0).x;
            return Math.abs(sx - (fx + first.width)) < 1 && Math.abs(ix - (sx + second.width + 18)) < 1 && Math.abs(cx - (ix + info.width + 18)) < 1;
        }, 2000);
    }

    function cleanup() {
        dragController.clear();
        SystemTray.items.values = [];
        if (rightStatus.tray) {
            rightStatus.tray.expanded = false;
            rightStatus.tray.managePopupOpen = false;
        }
    }

    function centerInCase(item) {
        return item.mapToItem(testCase, item.width / 2, item.height / 2);
    }

    function dragItem(item, toX, toY) {
        const start = centerInCase(item);
        mousePress(testCase, start.x, start.y, Qt.LeftButton);
        mouseMove(testCase, start.x + (toX - start.x) * 0.4, start.y + (toY - start.y) * 0.4, 20, Qt.LeftButton);
        mouseMove(testCase, toX, toY, 20, Qt.LeftButton);
        mouseRelease(testCase, toX, toY, Qt.LeftButton);
    }

    function test_clickWithoutDragStillActivatesWidget() {
        const first = rightStatus.slotFor("test.first");
        const pt = centerInCase(first);
        mouseClick(testCase, pt.x, pt.y, Qt.LeftButton);
        compare(mutations, 0);
        compare(activations.length, 1);
        compare(activations[0].id, "test.first");
        compare(activations[0].button, Qt.LeftButton);
    }

    function test_rightAndMiddleClickPassThroughToWidget() {
        const first = rightStatus.slotFor("test.first");
        const pt = centerInCase(first);
        mouseClick(testCase, pt.x, pt.y, Qt.RightButton);
        mouseClick(testCase, pt.x, pt.y, Qt.MiddleButton);
        compare(mutations, 0);
        compare(activations.length, 2);
        compare(activations[0].button, Qt.RightButton);
        compare(activations[1].button, Qt.MiddleButton);
    }

    function test_dragReordersWithinRightSectionUsingStandardSettingsOnly() {
        const first = rightStatus.slotFor("test.first");
        const second = rightStatus.slotFor("test.second");
        const leftOfFirst = first.mapToItem(testCase, 2, first.height / 2);
        dragItem(second, leftOfFirst.x, leftOfFirst.y);
        compare(mutations, 1);
        compare(currentConfig.layout.right.map(Logic.entryId), ["omarchy.tray", "test.second", "test.first"]);
        compare(currentConfig.layout.right[1].customSetting, 2);
        compare(currentConfig.layout.right[2].customSetting, 1);
        compare(Object.keys(currentConfig).sort(), ["id", "layout"]);
        compare(activations.length, 0);
    }

    function test_clockIsNotMovableAndAlwaysStaysLast() {
        const clock = rightStatus.slotFor("omarchy.clock");
        const first = rightStatus.slotFor("test.first");
        const firstPt = centerInCase(first);

        // Attempting to drag the clock does nothing.
        dragItem(clock, firstPt.x, firstPt.y);
        compare(mutations, 0);
        compare(currentConfig.layout.center.map(Logic.entryId), ["omarchy.indicators", "omarchy.clock"]);

        // Dragging a widget over and to the right of the clock keeps clock last.
        const rightOfClock = clock.mapToItem(testCase, clock.width - 2, clock.height / 2);
        dragItem(first, rightOfClock.x, rightOfClock.y);
        compare(mutations, 1);
        compare(currentConfig.layout.centerEnd.map(Logic.entryId), ["test.info", "test.first"]);
        const order = rightStatus.widgetState().map(function (entry) {
            return entry.id;
        });
        compare(order[order.length - 1], "omarchy.clock");
    }

    function test_dragAcrossControlsAndInformationGroups() {
        const second = rightStatus.slotFor("test.second");
        const info = rightStatus.slotFor("test.info");
        const beforeInfo = info.mapToItem(testCase, 2, info.height / 2);
        dragItem(second, beforeInfo.x, beforeInfo.y);
        compare(mutations, 1);
        compare(currentConfig.layout.right.map(Logic.entryId), ["omarchy.tray", "test.first"]);
        compare(currentConfig.layout.centerEnd.map(Logic.entryId), ["test.second", "test.info"]);
    }

    function test_dragIntoTrayDrawerAndBackOut() {
        const second = rightStatus.slotFor("test.second");
        const start = centerInCase(second);

        // Start dragging second so tray opens its drawer, then drop inside drawer.
        mousePress(testCase, start.x, start.y, Qt.LeftButton);
        mouseMove(testCase, start.x - 14, start.y, 20, Qt.LeftButton);
        tryVerify(function () {
            return dragController.active && !!rightStatus.tray && rightStatus.tray.visible && rightStatus.tray.width > 30;
        }, 1000);
        const drawerTarget = rightStatus.tray.mapToItem(testCase, rightStatus.tray.width - 6, rightStatus.tray.height / 2);
        mouseMove(testCase, drawerTarget.x, drawerTarget.y, 20, Qt.LeftButton);
        verify(dragController.dropIntoTray);
        mouseRelease(testCase, drawerTarget.x, drawerTarget.y, Qt.LeftButton);

        compare(mutations, 1);
        compare(currentConfig.layout.tray.map(Logic.entryId), ["test.second"]);
        compare(currentConfig.layout.right.map(Logic.entryId), ["omarchy.tray", "test.first"]);
        compare(currentConfig.layout.tray[0].customSetting, 2);

        // Expand tray drawer and drag test.second back out after test.first.
        rightStatus.tray.expanded = true;
        tryVerify(function () {
            rightStatus.forceLayoutNow();
            const hosted = rightStatus.slotFor("test.second");
            return !!hosted && hosted.width > 0 && rightStatus.tray.revealProgress === 1 && rightStatus.tray.revealExtent >= hosted.width;
        }, 1000);
        const traySecond = rightStatus.slotFor("test.second");
        const first = rightStatus.slotFor("test.first");
        const afterFirst = first.mapToItem(testCase, first.width - 2, first.height / 2);
        dragItem(traySecond, afterFirst.x, afterFirst.y);

        compare(mutations, 2);
        compare(currentConfig.layout.tray.length, 0);
        compare(currentConfig.layout.right.map(Logic.entryId), ["omarchy.tray", "test.first", "test.second"]);
    }

    function test_dragOutsideStatusAreaCancelsWithoutMutatingConfig() {
        const second = rightStatus.slotFor("test.second");
        dragItem(second, 200, 10);
        compare(mutations, 0);
        compare(currentConfig.layout.right.map(Logic.entryId), ["omarchy.tray", "test.first", "test.second"]);
    }

    function test_draggingTrayWidgetReordersTrayOnBarAndPreservesSettings() {
        const config = baseConfig();
        config.layout.right = [
            {
                id: "omarchy.tray",
                pinned: ["discord"]
            },
            {
                id: "test.first",
                customSetting: 1
            }
        ];
        config.layout.tray = [
            {
                id: "test.second",
                customSetting: 2
            }
        ];
        currentConfig = config;
        tryVerify(function () {
            rightStatus.forceLayoutNow();
            const tray = rightStatus.tray;
            const first = rightStatus.slotFor("test.first");
            return !!tray && tray.visible && tray.width > 0 && !!first && first.width > 0 && tray.mapToItem(testCase, 0, 0).x + tray.width <= first.mapToItem(testCase, 0, 0).x + 1;
        }, 1000);

        // Clicking the chevron toggles the manage popup without mutating config.
        let chevronPt = rightStatus.tray.mapToItem(testCase, rightStatus.tray.chevronWidth / 2, rightStatus.tray.height / 2);
        mouseClick(testCase, chevronPt.x, chevronPt.y, Qt.LeftButton);
        verify(rightStatus.tray.managePopupOpen);
        compare(mutations, 0);
        rightStatus.forceLayoutNow();
        chevronPt = rightStatus.tray.mapToItem(testCase, rightStatus.tray.chevronWidth / 2, rightStatus.tray.height / 2);
        mouseClick(testCase, chevronPt.x, chevronPt.y, Qt.LeftButton);
        verify(!rightStatus.tray.managePopupOpen);

        // Right-clicking the chevron also toggles the manage popup.
        rightStatus.forceLayoutNow();
        chevronPt = rightStatus.tray.mapToItem(testCase, rightStatus.tray.chevronWidth / 2, rightStatus.tray.height / 2);
        mouseClick(testCase, chevronPt.x, chevronPt.y, Qt.RightButton);
        verify(rightStatus.tray.managePopupOpen);
        mouseClick(testCase, chevronPt.x, chevronPt.y, Qt.RightButton);
        verify(!rightStatus.tray.managePopupOpen);

        // Dragging the tray by its chevron moves omarchy.tray after test.first.
        const first = rightStatus.slotFor("test.first");
        const start = rightStatus.tray.mapToItem(testCase, rightStatus.tray.chevronWidth / 2, rightStatus.tray.height / 2);
        const afterFirst = first.mapToItem(testCase, first.width - 2, first.height / 2);
        mousePress(testCase, start.x, start.y, Qt.LeftButton);
        mouseMove(testCase, start.x + 10, start.y, 20, Qt.LeftButton);
        verify(dragController.active);
        verify(!dragController.traySectionDragActive);
        mouseMove(testCase, afterFirst.x, afterFirst.y, 20, Qt.LeftButton);
        mouseRelease(testCase, afterFirst.x, afterFirst.y, Qt.LeftButton);

        compare(mutations, 1);
        compare(currentConfig.layout.right.map(Logic.entryId), ["test.first", "omarchy.tray"]);
        compare(currentConfig.layout.right[1].pinned, ["discord"]);
        compare(currentConfig.layout.tray.map(Logic.entryId), ["test.second"]);
    }

    function test_reorderingWidgetsInsideTrayDrawer() {
        const config = baseConfig();
        config.layout.right = [
            {
                id: "omarchy.tray"
            }
        ];
        config.layout.tray = [
            {
                id: "test.first",
                customSetting: 1
            },
            {
                id: "test.second",
                customSetting: 2
            }
        ];
        currentConfig = config;
        tryVerify(function () {
            rightStatus.forceLayoutNow();
            return !!rightStatus.tray && rightStatus.tray.visible;
        }, 1000);
        rightStatus.tray.expanded = true;
        tryVerify(function () {
            rightStatus.forceLayoutNow();
            const first = rightStatus.slotFor("test.first");
            const second = rightStatus.slotFor("test.second");
            return !!first && first.width > 0 && !!second && second.width > 0 && rightStatus.tray.revealExtent >= first.width + second.width && centerInCase(first).x + 10 < centerInCase(second).x;
        }, 1000);

        const first = rightStatus.slotFor("test.first");
        const second = rightStatus.slotFor("test.second");
        const beforeFirst = first.mapToItem(testCase, 2, first.height / 2);
        dragItem(second, beforeFirst.x, beforeFirst.y);

        compare(mutations, 1);
        compare(currentConfig.layout.tray.map(Logic.entryId), ["test.second", "test.first"]);
        compare(currentConfig.layout.tray[0].customSetting, 2);
        compare(currentConfig.layout.tray[1].customSetting, 1);
    }

    function test_trayIconPinAndHideUseStandardOmarchySettings() {
        SystemTray.items.values = [
            {
                id: "discord",
                title: "Discord",
                tooltipTitle: "Discord",
                icon: "",
                status: 1,
                hasMenu: false,
                onlyMenu: false,
                menu: null
            },
            {
                id: "steam",
                title: "Steam",
                tooltipTitle: "Steam",
                icon: "",
                status: 1,
                hasMenu: false,
                onlyMenu: false,
                menu: null
            }
        ];
        tryVerify(function () {
            rightStatus.forceLayoutNow();
            return !!rightStatus.tray && rightStatus.tray.visible && rightStatus.tray.itemCount === 2;
        }, 1000);

        // Initial config pins discord; steam stays in the drawer.
        compare(rightStatus.tray.pinnedCount, 1);
        compare(rightStatus.tray.drawerCount, 1);

        // Pinning steam moves it out of the drawer and writes to omarchy.tray.pinned.
        verify(rightStatus.tray.togglePin("steam"));
        compare(currentConfig.layout.right[0].pinned, ["discord", "steam"]);
        compare(currentConfig.layout.right[0].hidden, []);
        compare(rightStatus.tray.pinnedCount, 2);
        compare(rightStatus.tray.drawerCount, 0);

        // Hiding discord removes it from pinned and writes to omarchy.tray.hidden.
        verify(rightStatus.tray.toggleHide("discord"));
        compare(currentConfig.layout.right[0].pinned, ["steam"]);
        compare(currentConfig.layout.right[0].hidden, ["discord"]);
        compare(rightStatus.tray.pinnedCount, 1);
        compare(rightStatus.tray.drawerCount, 0);

        // Unhiding discord returns it to the drawer.
        verify(rightStatus.tray.toggleHide("discord"));
        compare(currentConfig.layout.right[0].hidden, []);
        compare(rightStatus.tray.drawerCount, 1);
        compare(Object.keys(currentConfig).sort(), ["id", "layout"]);

        // Closing the manage popup via owner close keeps it reopenable.
        rightStatus.tray.toggleManagePopup();
        verify(rightStatus.tray.managePopupOpen);
        rightStatus.tray.close();
        verify(!rightStatus.tray.managePopupOpen);
        rightStatus.tray.toggleManagePopup();
        verify(rightStatus.tray.managePopupOpen);
        rightStatus.tray.close();
    }

    function test_draggingTrayAppIconsPinsReordersAndUnpins() {
        let activated = [];
        SystemTray.items.values = [
            {
                id: "discord",
                title: "Discord",
                tooltipTitle: "Discord",
                icon: "",
                status: 1,
                hasMenu: false,
                onlyMenu: false,
                menu: null,
                activate: function () {
                    activated.push("discord");
                },
                secondaryActivate: function () {},
                scroll: function () {}
            },
            {
                id: "steam",
                title: "Steam",
                tooltipTitle: "Steam",
                icon: "",
                status: 1,
                hasMenu: false,
                onlyMenu: false,
                menu: null,
                activate: function () {
                    activated.push("steam");
                },
                secondaryActivate: function () {},
                scroll: function () {}
            }
        ];
        const cfg = baseConfig();
        cfg.layout.right[0] = {
            id: "omarchy.tray",
            pinned: ["discord"],
            hidden: []
        };
        currentConfig = cfg;
        tryVerify(function () {
            rightStatus.forceLayoutNow();
            return !!rightStatus.tray && rightStatus.tray.visible && rightStatus.tray.pinnedCount === 1 && rightStatus.tray.drawerCount === 1;
        }, 1000);

        // Open drawer, drag steam past the drawer to pin it after discord.
        rightStatus.tray.expanded = true;
        tryVerify(function () {
            rightStatus.forceLayoutNow();
            return rightStatus.tray.revealProgress === 1 && rightStatus.tray.revealExtent >= 24;
        }, 1000);

        const steamX = rightStatus.tray.mapToItem(testCase, rightStatus.tray.chevronWidth + 12, 16);
        const pastPinned = rightStatus.tray.mapToItem(testCase, rightStatus.tray.width + 12, 16);
        mousePress(testCase, steamX.x, steamX.y, Qt.LeftButton);
        mouseMove(testCase, pastPinned.x, pastPinned.y, 20);
        mouseRelease(testCase, pastPinned.x, pastPinned.y, Qt.LeftButton);
        compare(currentConfig.layout.right[0].pinned, ["discord", "steam"]);
        compare(rightStatus.tray.pinnedCount, 2);
        compare(rightStatus.tray.drawerCount, 0);

        // Click pinned steam without dragging still activates it.
        rightStatus.forceLayoutNow();
        const pinnedSteamPt = rightStatus.tray.mapToItem(testCase, rightStatus.tray.width - 12, 16);
        mouseClick(testCase, pinnedSteamPt.x, pinnedSteamPt.y, Qt.LeftButton);
        compare(activated, ["steam"]);

        // Drag pinned steam before pinned discord to reorder pinned list.
        const beforeDiscordPt = rightStatus.tray.mapToItem(testCase, rightStatus.tray.chevronWidth + 2, 16);
        mousePress(testCase, pinnedSteamPt.x, pinnedSteamPt.y, Qt.LeftButton);
        mouseMove(testCase, beforeDiscordPt.x, beforeDiscordPt.y, 20);
        mouseRelease(testCase, beforeDiscordPt.x, beforeDiscordPt.y, Qt.LeftButton);
        compare(currentConfig.layout.right[0].pinned, ["steam", "discord"]);

        // Drag pinned discord left onto the chevron/drawer to unpin it.
        rightStatus.forceLayoutNow();
        const pinnedDiscordPt = rightStatus.tray.mapToItem(testCase, rightStatus.tray.width - 12, 16);
        const intoDrawerPt = rightStatus.tray.mapToItem(testCase, 8, 16);
        mousePress(testCase, pinnedDiscordPt.x, pinnedDiscordPt.y, Qt.LeftButton);
        mouseMove(testCase, intoDrawerPt.x, intoDrawerPt.y, 20);
        mouseRelease(testCase, intoDrawerPt.x, intoDrawerPt.y, Qt.LeftButton);
        compare(currentConfig.layout.right[0].pinned, ["steam"]);
        compare(rightStatus.tray.pinnedCount, 1);
        compare(rightStatus.tray.drawerCount, 1);
    }

    function test_trayManageMenuButtonsTogglePinAndHide() {
        SystemTray.items.values = [
            {
                id: "discord",
                title: "Discord",
                tooltipTitle: "Discord",
                icon: "",
                status: 1,
                hasMenu: false,
                onlyMenu: false,
                menu: null
            },
            {
                id: "steam",
                title: "Steam",
                tooltipTitle: "Steam",
                icon: "",
                status: 1,
                hasMenu: false,
                onlyMenu: false,
                menu: null
            }
        ];
        const cfg = baseConfig();
        cfg.layout.right[0] = {
            id: "omarchy.tray",
            pinned: ["discord"],
            hidden: []
        };
        currentConfig = cfg;
        tryVerify(function () {
            rightStatus.forceLayoutNow();
            return !!rightStatus.tray && rightStatus.tray.visible && rightStatus.tray.itemCount === 2;
        }, 1000);

        const chevronPt = rightStatus.tray.mapToItem(testCase, rightStatus.tray.chevronWidth / 2, rightStatus.tray.height / 2);
        mouseClick(testCase, chevronPt.x, chevronPt.y, Qt.LeftButton);
        verify(rightStatus.tray.managePopupOpen);

        function findActionPill(item, label) {
            if (!item)
                return null;
            if (item.labelText === label && typeof item.triggered === "function")
                return item;
            for (let index = 0; index < item.children.length; index++) {
                const found = findActionPill(item.children[index], label);
                if (found)
                    return found;
            }
            return null;
        }

        const pinButton = findActionPill(rightStatus.tray, "Pin");
        verify(!!pinButton);
        pinButton.triggered();
        compare(currentConfig.layout.right[0].pinned, ["discord", "steam"]);
        verify(rightStatus.tray.managePopupOpen);

        const hideButton = findActionPill(rightStatus.tray, "Hide");
        verify(!!hideButton);
        hideButton.triggered();
        compare(currentConfig.layout.right[0].hidden.length, 1);
        verify(rightStatus.tray.managePopupOpen);

        // Close and reopen via chevron click to confirm open binding remains intact.
        rightStatus.tray.close();
        verify(!rightStatus.tray.managePopupOpen);
        rightStatus.forceLayoutNow();
        const chevronAgain = rightStatus.tray.mapToItem(testCase, rightStatus.tray.chevronWidth / 2, rightStatus.tray.height / 2);
        mouseClick(testCase, chevronAgain.x, chevronAgain.y, Qt.LeftButton);
        verify(rightStatus.tray.managePopupOpen);
        rightStatus.tray.close();
    }

    function test_dragIntoTrayWithAnimationsEnabled() {
        fakeBar.reducedMotion = false;
        try {
            const second = rightStatus.slotFor("test.second");
            const start = centerInCase(second);
            mousePress(testCase, start.x, start.y, Qt.LeftButton);
            mouseMove(testCase, start.x - 14, start.y, 20);
            tryVerify(function () {
                return dragController.active && !!rightStatus.tray && rightStatus.tray.revealProgress > 0.9;
            }, 1500);
            rightStatus.forceLayoutNow();
            const drawerTarget = rightStatus.tray.mapToItem(testCase, rightStatus.tray.width - 6, rightStatus.tray.height / 2);
            mouseMove(testCase, drawerTarget.x, drawerTarget.y, 20);
            verify(dragController.dropIntoTray);
            mouseRelease(testCase, drawerTarget.x, drawerTarget.y, Qt.LeftButton);
            tryVerify(function () {
                return currentConfig.layout.tray.length === 1;
            }, 1000);
            compare(currentConfig.layout.tray.map(Logic.entryId), ["test.second"]);
        } finally {
            fakeBar.reducedMotion = true;
        }
    }
}
