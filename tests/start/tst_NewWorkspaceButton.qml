import QtQuick
import QtTest
import "../../qml/WorkspaceLogic.js" as WorkspaceLogic
import "../../qml/components"

TestCase {
    id: testCase

    name: "NewWorkspaceButton"
    when: windowShown
    visible: true
    width: 640
    height: 160

    property var activations: []
    property var startToggles: []
    property var groupMoves: []
    property string shownHint: ""
    property var hintTarget: null

    QtObject {
        id: fakePins

        property var pins: ["alpha"]
        property int revision: 0
        property bool loaded: true

        function isPinned(desktopId) {
            return pins.indexOf(desktopId) !== -1;
        }
    }

    QtObject {
        id: fakeCatalog

        property int indexRevision: 0
        property int revision: 0

        function presentationForId(desktopId) {
            return {
                id: desktopId,
                name: desktopId,
                icon: ""
            };
        }

        function entryForId(desktopId) {
            return presentationForId(desktopId);
        }

        function iconSource(name) {
            return "";
        }

        function launch() {
            return true;
        }

        function launchFromPointer() {
            return true;
        }
    }

    QtObject {
        id: fakeWorkspaces

        property int revision: 0
        property var blocks: ({
                "eDP-1": 0,
                "DP-1": 1
            })
        property var activeByMonitor: ({
                "eDP-1": 1,
                "DP-1": 12
            })

        function activeIdForMonitor(monitorName) {
            return Number(activeByMonitor[monitorName] || 0);
        }

        function blockForMonitor(monitorName) {
            return monitorName in blocks ? blocks[monitorName] : 0;
        }

        function labelForId(id) {
            return WorkspaceLogic.label(id);
        }

        function activate(id, monitorName) {
            testCase.activations = testCase.activations.concat([
                {
                    id: id,
                    monitor: monitorName
                }
            ]);
            const next = Object.assign({}, activeByMonitor);
            next[monitorName] = id;
            activeByMonitor = next;
            revision++;
            return true;
        }
    }

    QtObject {
        id: fakeBar

        property real barHeight: 44
        property color background: "#111111"
        property var activePopout: null
        property bool reducedMotion: true

        function motionDuration(duration) {
            return reducedMotion ? 0 : duration;
        }

        function shortcut(description) {
            return "";
        }

        function showTooltip(target, text) {
            if (target && target.tooltipHovered) {
                testCase.shownHint = text;
                testCase.hintTarget = target;
            }
        }

        function hideTooltip(target) {
            if (testCase.hintTarget === target) {
                testCase.shownHint = "";
                testCase.hintTarget = null;
            }
        }

        function clearTooltip() {
            testCase.shownHint = "";
            testCase.hintTarget = null;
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

        function toggleStartMenu(screenName) {
            testCase.startToggles = testCase.startToggles.concat([screenName]);
            return true;
        }
    }

    ListModel {
        id: taskModel
    }

    Item {
        id: barSurface

        x: 0
        y: 96
        width: 640
        height: 44

        TaskLane {
            id: taskLane

            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            sectionGap: 12
            model: taskModel
            actions: null
            workspaceModel: fakeWorkspaces
            applicationCatalog: fakeCatalog
            pinnedApplications: fakePins
            bar: fakeBar
            barHeight: fakeBar.barHeight
            uiScale: 1
            screenName: "eDP-1"
            onGroupMoved: function (source, target) {
                testCase.groupMoves = testCase.groupMoves.concat([
                    {
                        source: source,
                        target: target
                    }
                ]);
            }
        }
    }

    function setTasks(entries) {
        taskModel.clear();
        for (let index = 0; index < entries.length; index++) {
            const entry = entries[index];
            taskModel.append({
                workspaceLabel: entry.label,
                taskWorkspaceId: entry.workspaceId,
                address: "0x" + (index + 1),
                title: entry.title || ("App " + (index + 1)),
                appId: "app",
                desktopId: "app",
                iconName: "",
                active: entry.active === true,
                urgent: false,
                minimized: false,
                fullscreen: false,
                maximized: false,
                floating: false
            });
        }
        waitForRendering(taskLane);
    }

    function centerInCase(item) {
        return item.mapToItem(testCase, item.width / 2, item.height / 2);
    }

    function init() {
        barSurface.width = 640;
        taskLane.screenName = "eDP-1";
        taskLane.uiScale = 1;
        taskLane.draggedGroup = 0;
        taskLane.cancelPinDrag();
        fakeBar.activePopout = null;
        fakeBar.reducedMotion = true;
        fakeWorkspaces.activeByMonitor = {
            "eDP-1": 1,
            "DP-1": 12
        };
        fakeWorkspaces.revision++;
        activations = [];
        startToggles = [];
        groupMoves = [];
        shownHint = "";
        hintTarget = null;
        mouseMove(testCase, 620, 10);
        setTasks([
            {
                label: "1",
                workspaceId: 1,
                title: "Browser",
                active: true
            }
        ]);
    }

    function cleanup() {
        fakeBar.activePopout = null;
        mouseMove(testCase, 620, 10);
    }

    function test_hiddenUntilHoveredAndActivatesNextWorkspace() {
        const button = taskLane.newWorkspaceControl;
        compare(taskLane.nextWorkspaceId, 2);
        compare(taskLane.nextWorkspaceLabel, "2");
        verify(!taskLane.newWorkspaceShown);
        verify(!button.visible);

        // Hover empty space inside the taskbar.
        const emptyPoint = taskLane.mapToItem(testCase, taskLane.width - 40, taskLane.height / 2);
        mouseMove(testCase, emptyPoint.x, emptyPoint.y);
        tryVerify(function () {
            return taskLane.newWorkspaceShown && button.visible;
        }, 1000);
        verify(!taskLane.newWorkspaceOverlay);

        // Hover and click the new-workspace button.
        const buttonPoint = centerInCase(button);
        mouseMove(testCase, buttonPoint.x, buttonPoint.y);
        compare(shownHint, "Open workspace 2");
        mouseClick(testCase, buttonPoint.x, buttonPoint.y, Qt.LeftButton);

        compare(activations.length, 1);
        compare(activations[0].id, 2);
        compare(activations[0].monitor, "eDP-1");
        // Now on empty workspace 2, the active-empty badge stays visible in place.
        compare(taskLane.newWorkspaceMode, "active-empty");
        verify(taskLane.newWorkspaceActiveEmpty);
        compare(taskLane.nextWorkspaceId, 2);
        compare(taskLane.nextWorkspaceLabel, "2");
        verify(taskLane.newWorkspaceShown);
        verify(taskLane.newWorkspaceControl.visible);

        // Moving the mouse away keeps the active empty workspace badge visible.
        mouseMove(testCase, 620, 10);
        verify(taskLane.newWorkspaceShown);
        verify(taskLane.newWorkspaceControl.visible);

        // Opening a popout (e.g. Start menu) keeps the active empty workspace visible.
        fakeBar.activePopout = fakeBar;
        verify(taskLane.newWorkspaceShown);
        fakeBar.activePopout = null;

        // Clicking the active empty workspace badge toggles the Start menu on this monitor.
        const activePoint = centerInCase(taskLane.newWorkspaceControl);
        mouseMove(testCase, activePoint.x, activePoint.y);
        compare(shownHint, "Open Start on workspace 2");
        mouseClick(testCase, activePoint.x, activePoint.y, Qt.LeftButton);
        compare(startToggles, ["eDP-1"]);
        compare(activations.length, 1);

        // Switching back to workspace 1 returns to hover-only create mode and hides when unhovered.
        mouseMove(testCase, 620, 10);
        fakeWorkspaces.activeByMonitor = {
            "eDP-1": 1,
            "DP-1": 12
        };
        fakeWorkspaces.revision++;
        compare(taskLane.newWorkspaceMode, "create");
        verify(!taskLane.newWorkspaceActiveEmpty);
        tryVerify(function () {
            return !taskLane.newWorkspaceShown && !taskLane.newWorkspaceControl.visible;
        }, 1000);
    }

    function test_openingAppOnActiveEmptyWorkspaceTransitionsToNextCreateSlot() {
        fakeBar.reducedMotion = false;
        const button = taskLane.newWorkspaceControl;
        const point = taskLane.mapToItem(testCase, taskLane.width - 40, taskLane.height / 2);
        mouseMove(testCase, point.x, point.y);
        tryVerify(function () {
            return taskLane.newWorkspaceShown && button.visible;
        }, 1000);
        const buttonPoint = centerInCase(button);
        mouseClick(testCase, buttonPoint.x, buttonPoint.y, Qt.LeftButton);
        verify(taskLane.newWorkspaceActiveEmpty);
        compare(taskLane.nextWorkspaceLabel, "2");

        mouseMove(testCase, 620, 10);
        verify(taskLane.newWorkspaceShown);

        // Launching an app on workspace 2 moves 2 into the task list without
        // flashing the unhovered create button (3) even with animations enabled.
        setTasks([
            {
                label: "1",
                workspaceId: 1,
                title: "Browser"
            },
            {
                label: "2",
                workspaceId: 2,
                title: "Terminal",
                active: true
            }
        ]);
        compare(taskLane.newWorkspaceMode, "create");
        compare(taskLane.nextWorkspaceId, 3);
        compare(taskLane.nextWorkspaceLabel, "3");
        verify(!taskLane.newWorkspaceShown);
        compare(taskLane.newWorkspaceControl.opacity, 0);
        verify(!taskLane.newWorkspaceControl.visible);
    }

    function test_multiMonitorUsesMonitorBlockAndLabel() {
        taskLane.screenName = "DP-1";
        setTasks([
            {
                label: "1",
                workspaceId: 11,
                title: "Mail"
            },
            {
                label: "2",
                workspaceId: 12,
                title: "Terminal",
                active: true
            }
        ]);
        compare(taskLane.nextWorkspaceId, 13);
        compare(taskLane.nextWorkspaceLabel, "3");

        const point = taskLane.mapToItem(testCase, taskLane.width - 40, taskLane.height / 2);
        mouseMove(testCase, point.x, point.y);
        const button = taskLane.newWorkspaceControl;
        tryVerify(function () {
            return taskLane.newWorkspaceShown && button.visible;
        }, 1000);

        const buttonPoint = centerInCase(button);
        mouseClick(testCase, buttonPoint.x, buttonPoint.y, Qt.LeftButton);
        compare(activations.length, 1);
        compare(activations[0].id, 13);
        compare(activations[0].monitor, "DP-1");
    }

    function test_hoverDoesNotResizeTasksOrTriggerOverflow() {
        const longTitle = "A long document title that fits comfortably in the bar";
        setTasks([
            {
                label: "1",
                workspaceId: 1,
                title: longTitle,
                active: true
            },
            {
                label: "2",
                workspaceId: 2,
                title: longTitle
            },
            {
                label: "3",
                workspaceId: 3,
                title: longTitle
            }
        ]);
        const before = taskLane.sizingState();
        verify(!before.overflow);

        const point = taskLane.mapToItem(testCase, 100, taskLane.height / 2);
        mouseMove(testCase, point.x, point.y);
        tryVerify(function () {
            return taskLane.newWorkspaceShown;
        }, 1000);

        const after = taskLane.sizingState();
        compare(after.overflow, before.overflow);
        compare(after.cap, before.cap);
        compare(after.contentWidth, before.contentWidth);
        compare(after.tasks.length, before.tasks.length);
        for (let index = 0; index < before.tasks.length; index++)
            compare(after.tasks[index].width, before.tasks[index].width);
    }

    function test_hiddenDuringPopoutDragOrWhenNoTasks() {
        const point = taskLane.mapToItem(testCase, taskLane.width - 40, taskLane.height / 2);
        mouseMove(testCase, point.x, point.y);
        tryVerify(function () {
            return taskLane.newWorkspaceShown;
        }, 1000);

        fakeBar.activePopout = fakeBar;
        verify(!taskLane.newWorkspaceShown);
        fakeBar.activePopout = null;
        tryVerify(function () {
            return taskLane.newWorkspaceShown;
        }, 1000);

        taskLane.draggedGroup = 1;
        verify(!taskLane.newWorkspaceShown);
        taskLane.draggedGroup = 0;
        tryVerify(function () {
            return taskLane.newWorkspaceShown;
        }, 1000);

        setTasks([]);
        compare(taskLane.nextWorkspaceId, 0);
        verify(!taskLane.newWorkspaceShown);
    }

    function test_keyboardFocusRevealsAndActivates() {
        const button = taskLane.newWorkspaceControl;
        verify(!taskLane.newWorkspaceShown);
        button.forceActiveFocus();
        tryVerify(function () {
            return taskLane.newWorkspaceShown && button.visible;
        }, 1000);
        keyClick(Qt.Key_Return);
        compare(activations.length, 1);
        compare(activations[0].id, 2);
    }

    function test_inPlaceGapButtonsActivateAndToggleStart() {
        setTasks([
            {
                label: "2",
                workspaceId: 2,
                title: "Browser",
                active: true
            },
            {
                label: "5",
                workspaceId: 5,
                title: "Code"
            }
        ]);
        fakeWorkspaces.activeByMonitor = {
            "eDP-1": 2,
            "DP-1": 12
        };
        fakeWorkspaces.revision++;
        waitForRendering(taskLane);

        function findByName(item, name) {
            if (!item)
                return null;
            if (item.objectName === name && item.visible)
                return item;
            for (let index = 0; index < item.children.length; index++) {
                const found = findByName(item.children[index], name);
                if (found)
                    return found;
            }
            return null;
        }

        // Consecutive empty slots all appear in place: 1 (before 2), plus 3 and 4 (between 2 and 5).
        const gap1 = findByName(taskLane, "gapWorkspaceButton-1");
        const gap3 = findByName(taskLane, "gapWorkspaceButton-3");
        const gap4 = findByName(taskLane, "gapWorkspaceButton-4");
        verify(gap1 !== null);
        verify(gap3 !== null);
        verify(gap4 !== null);
        // Trailing hover slot still targets 6.
        compare(taskLane.newWorkspaceMode, "create");
        compare(taskLane.nextWorkspaceId, 6);

        // Clicking gap 4 switches to workspace 4 and activates it in place.
        const point4 = centerInCase(gap4);
        mouseMove(testCase, point4.x, point4.y);
        compare(shownHint, "Open workspace 4");
        mouseClick(testCase, point4.x, point4.y, Qt.LeftButton);
        compare(activations.length, 1);
        compare(activations[0].id, 4);
        compare(activations[0].monitor, "eDP-1");
        compare(taskLane.newWorkspaceMode, "none");
        verify(!taskLane.newWorkspaceShown);

        // Moving away and back shows the Start-menu hint, and clicking toggles Start.
        mouseMove(testCase, 620, 10);
        mouseMove(testCase, point4.x, point4.y);
        compare(shownHint, "Open Start on workspace 4");
        mouseClick(testCase, point4.x, point4.y, Qt.LeftButton);
        compare(startToggles, ["eDP-1"]);
    }

    function test_clickingWorkspaceHandleSwitchesWithoutDragging() {
        setTasks([
            {
                label: "1",
                workspaceId: 1,
                title: "Browser",
                active: true
            },
            {
                label: "2",
                workspaceId: 2,
                title: "Terminal"
            }
        ]);

        function findByName(item, name) {
            if (!item)
                return null;
            if (item.objectName === name && item.visible)
                return item;
            for (let index = 0; index < item.children.length; index++) {
                const found = findByName(item.children[index], name);
                if (found)
                    return found;
            }
            return null;
        }

        const handle2 = findByName(taskLane, "workspaceHandle-2");
        verify(handle2 !== null);
        verify(handle2.activeFocusOnTab);
        const point = centerInCase(handle2);
        mouseMove(testCase, point.x, point.y);
        compare(shownHint, "Workspace 2\nDrag to reorder");
        mouseClick(testCase, point.x, point.y, Qt.LeftButton);
        compare(activations.length, 1);
        compare(activations[0].id, 2);
        compare(activations[0].monitor, "eDP-1");
        verify(!handle2.activeFocus);

        // Keyboard focus activates the workspace handle without mouse input.
        handle2.forceActiveFocus(Qt.TabFocusReason);
        verify(handle2.activeFocus);
        keyClick(Qt.Key_Return);
        compare(activations.length, 2);
        compare(activations[1].id, 2);
    }

    function test_draggingWorkspaceInFrontOfEmptyGapEmitsGapTarget() {
        setTasks([
            {
                label: "2",
                workspaceId: 2,
                title: "Browser",
                active: true
            },
            {
                label: "4",
                workspaceId: 4,
                title: "Code"
            }
        ]);
        fakeWorkspaces.activeByMonitor = {
            "eDP-1": 2,
            "DP-1": 12
        };
        fakeWorkspaces.revision++;
        waitForRendering(taskLane);

        function findByName(item, name) {
            if (!item)
                return null;
            if (item.objectName === name && item.visible)
                return item;
            for (let index = 0; index < item.children.length; index++) {
                const found = findByName(item.children[index], name);
                if (found)
                    return found;
            }
            return null;
        }

        const handle4 = findByName(taskLane, "workspaceHandle-4");
        const gap3 = findByName(taskLane, "gapWorkspaceButton-3");
        const gap1 = findByName(taskLane, "gapWorkspaceButton-1");
        verify(handle4 !== null);
        verify(gap3 !== null);
        verify(gap1 !== null);

        // Drag workspace 4 left onto gap 3 (in front of empty slot 3).
        const start = centerInCase(handle4);
        const overGap3 = centerInCase(gap3);
        mousePress(testCase, start.x, start.y, Qt.LeftButton);
        mouseMove(testCase, overGap3.x, overGap3.y, 20, Qt.LeftButton);
        verify(taskLane.draggedGroup === 4);
        verify(taskLane.drop !== null);
        compare(taskLane.drop.id, 3);
        mouseRelease(testCase, overGap3.x, overGap3.y, Qt.LeftButton);
        compare(groupMoves.length, 1);
        compare(groupMoves[0].source, 4);
        compare(groupMoves[0].target, 3);
        compare(activations.length, 0);

        // Drag workspace 2 left onto leading gap 1 (in front of empty slot 1).
        const handle2 = findByName(taskLane, "workspaceHandle-2");
        verify(handle2 !== null);
        const start2 = centerInCase(handle2);
        const overGap1 = centerInCase(gap1);
        mousePress(testCase, start2.x, start2.y, Qt.LeftButton);
        mouseMove(testCase, overGap1.x, overGap1.y, 20, Qt.LeftButton);
        verify(taskLane.draggedGroup === 2);
        verify(taskLane.drop !== null);
        compare(taskLane.drop.id, 1);
        mouseRelease(testCase, overGap1.x, overGap1.y, Qt.LeftButton);
        compare(groupMoves.length, 2);
        compare(groupMoves[1].source, 2);
        compare(groupMoves[1].target, 1);
        compare(activations.length, 0);
    }
}
