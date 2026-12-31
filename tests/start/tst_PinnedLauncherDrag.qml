import QtQuick
import QtTest
import "../../qml/components"
import "../../qml/models"

TestCase {
    id: testCase

    name: "PinnedLauncherDrag"
    when: windowShown
    visible: true
    width: 600
    height: 160

    property var launches: []
    property int mutations: 0
    property var currentConfig: ({})
    property string shownHint: ""
    property var hintTarget: null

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

    TilelaneSettings {
        id: tilelaneSettings

        shell: fakeShell
        barConfig: testCase.currentConfig
    }

    PinnedApplications {
        id: pinnedApps

        settings: tilelaneSettings
        settingsKey: "tilelanePins"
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

        function launch(desktopId, floating) {
            testCase.launches = testCase.launches.concat([
                {
                    id: desktopId,
                    floating: floating === true
                }
            ]);
            return true;
        }

        function launchFromPointer(desktopId, modifiers) {
            return launch(desktopId, (modifiers & Qt.ControlModifier) !== 0);
        }
    }

    QtObject {
        id: fakeBar

        property real barHeight: 44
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
    }

    ListModel {
        id: emptyTasks
    }

    Item {
        id: barSurface

        x: 0
        y: 96
        width: 600
        height: 44

        TaskLane {
            id: taskLane

            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            sectionGap: 12
            model: emptyTasks
            actions: null
            applicationCatalog: fakeCatalog
            pinnedApplications: pinnedApps
            bar: fakeBar
            barHeight: fakeBar.barHeight
            uiScale: 1
        }
    }

    function baseConfig(pins) {
        return {
            id: "io.github.lexeko.tilelane",
            tilelaneSettingsVersion: 1,
            tilelanePins: pins
        };
    }

    function waitForPins(expected) {
        tryVerify(function () {
            taskLane.forcePinLayout();
            if (pinnedApps.pins.length !== expected.length)
                return false;
            for (let index = 0; index < expected.length; index++) {
                const item = taskLane.pinLauncherFor(expected[index]);
                if (!item || item.width <= 0)
                    return false;
                if (Math.abs(item.x - index * taskLane.pinStride) >= 1)
                    return false;
            }
            return true;
        }, 2000);
        waitForRendering(taskLane);
    }

    function init() {
        taskLane.cancelPinDrag();
        taskLane.uiScale = 1;
        fakeBar.barHeight = 44;
        fakeBar.reducedMotion = true;
        fakeBar.activePopout = null;
        launches = [];
        mutations = 0;
        shownHint = "";
        hintTarget = null;
        currentConfig = baseConfig(["alpha", "beta", "gamma", "delta"]);
        waitForPins(["alpha", "beta", "gamma", "delta"]);
    }

    function cleanup() {
        taskLane.cancelPinDrag();
        if (fakeBar.activePopout && typeof fakeBar.activePopout.close === "function")
            fakeBar.activePopout.close();
        mouseMove(testCase, 580, 10);
    }

    function centerInCase(item) {
        return item.mapToItem(testCase, item.width / 2, item.height / 2);
    }

    function dragPin(item, toX, toY) {
        const start = centerInCase(item);
        mousePress(testCase, start.x, start.y, Qt.LeftButton);
        mouseMove(testCase, start.x + (toX - start.x) * 0.4, start.y + (toY - start.y) * 0.4, 20, Qt.LeftButton);
        mouseMove(testCase, toX, toY, 20, Qt.LeftButton);
        mouseRelease(testCase, toX, toY, Qt.LeftButton);
    }

    function test_clicksWithoutDragStillLaunchAndOpenContextMenu() {
        const alpha = taskLane.pinLauncherFor("alpha");
        const pt = centerInCase(alpha);

        mouseClick(testCase, pt.x, pt.y, Qt.LeftButton);
        compare(mutations, 0);
        compare(launches.length, 1);
        compare(launches[0].id, "alpha");
        compare(launches[0].floating, false);

        mouseClick(testCase, pt.x, pt.y, Qt.LeftButton, Qt.ControlModifier);
        compare(mutations, 0);
        compare(launches.length, 2);
        compare(launches[1].id, "alpha");
        compare(launches[1].floating, true);

        mouseClick(testCase, pt.x, pt.y, Qt.RightButton);
        let menu = null;
        for (let index = 0; index < alpha.children.length; index++) {
            const child = alpha.children[index];
            if (child && "launcherOnly" in child && "open" in child) {
                menu = child;
                break;
            }
        }
        verify(menu !== null);
        verify(menu.open);
        menu.open = false;
        compare(mutations, 0);
        compare(launches.length, 2);
    }

    function test_dragRightReordersPinsWithoutLaunching() {
        const alpha = taskLane.pinLauncherFor("alpha");
        const gamma = taskLane.pinLauncherFor("gamma");
        const target = centerInCase(gamma);

        dragPin(alpha, target.x, target.y);

        compare(mutations, 1);
        compare(pinnedApps.pins, ["beta", "gamma", "alpha", "delta"]);
        compare(launches.length, 0);
        verify(!taskLane.pinDragging);
    }

    function test_dragLeftReordersPinsToFrontWithoutLaunching() {
        const alpha = taskLane.pinLauncherFor("alpha");
        const delta = taskLane.pinLauncherFor("delta");
        const target = alpha.mapToItem(testCase, 2, alpha.height / 2);

        dragPin(delta, target.x, target.y);

        compare(mutations, 1);
        compare(pinnedApps.pins, ["delta", "alpha", "beta", "gamma"]);
        compare(launches.length, 0);
        verify(!taskLane.pinDragging);
    }

    function test_droppingBackInOriginalSlotMakesNoMutationAndDoesNotLaunch() {
        const beta = taskLane.pinLauncherFor("beta");
        const start = centerInCase(beta);
        const gamma = taskLane.pinLauncherFor("gamma");
        const overGamma = centerInCase(gamma);

        mousePress(testCase, start.x, start.y, Qt.LeftButton);
        mouseMove(testCase, overGamma.x, overGamma.y, 20, Qt.LeftButton);
        verify(taskLane.pinDragging);
        compare(taskLane.pinDropTarget, 2);
        mouseMove(testCase, start.x, start.y, 20, Qt.LeftButton);
        compare(taskLane.pinDropTarget, 1);
        mouseRelease(testCase, start.x, start.y, Qt.LeftButton);

        compare(mutations, 0);
        compare(pinnedApps.pins, ["alpha", "beta", "gamma", "delta"]);
        compare(launches.length, 0);
        verify(!taskLane.pinDragging);
    }

    function test_dragOutsidePinAreaCancelsAndResetsSiblingShifts() {
        const alpha = taskLane.pinLauncherFor("alpha");
        const beta = taskLane.pinLauncherFor("beta");
        const gamma = taskLane.pinLauncherFor("gamma");
        const delta = taskLane.pinLauncherFor("delta");
        const start = centerInCase(alpha);
        const overGamma = centerInCase(gamma);

        mousePress(testCase, start.x, start.y, Qt.LeftButton);
        mouseMove(testCase, overGamma.x, overGamma.y, 20, Qt.LeftButton);
        verify(taskLane.pinDragging);
        verify(taskLane.pinDragInside);
        compare(taskLane.pinDropTarget, 2);
        compare(beta.dragShiftX, -taskLane.pinStride);
        compare(gamma.dragShiftX, -taskLane.pinStride);
        compare(delta.dragShiftX, 0);

        // Move far above the bar to cancel.
        mouseMove(testCase, overGamma.x, 10, 20, Qt.LeftButton);
        verify(taskLane.pinDragging);
        verify(!taskLane.pinDragInside);
        verify(alpha.dragOutside);
        compare(taskLane.pinDropTarget, -1);
        compare(beta.dragShiftX, 0);
        compare(gamma.dragShiftX, 0);
        mouseRelease(testCase, overGamma.x, 10, Qt.LeftButton);

        compare(mutations, 0);
        compare(pinnedApps.pins, ["alpha", "beta", "gamma", "delta"]);
        compare(launches.length, 0);
        verify(!taskLane.pinDragging);
    }

    function test_offCenterGrabDoesNotFlipSlotImmediately() {
        const alpha = taskLane.pinLauncherFor("alpha");
        const nearRightEdge = alpha.mapToItem(testCase, alpha.width - 3, alpha.height / 2);

        mousePress(testCase, nearRightEdge.x, nearRightEdge.y, Qt.LeftButton);
        mouseMove(testCase, nearRightEdge.x + 8, nearRightEdge.y, 20, Qt.LeftButton);
        verify(taskLane.pinDragging);
        compare(taskLane.pinDropTarget, 0);
        mouseRelease(testCase, nearRightEdge.x + 8, nearRightEdge.y, Qt.LeftButton);

        compare(mutations, 0);
        compare(pinnedApps.pins, ["alpha", "beta", "gamma", "delta"]);
        compare(launches.length, 0);
    }

    function test_singlePinnedAppDoesNotDragAndStillLaunches() {
        currentConfig = baseConfig(["solo"]);
        waitForPins(["solo"]);

        const solo = taskLane.pinLauncherFor("solo");
        verify(!solo.dragEnabled);
        const start = centerInCase(solo);

        mousePress(testCase, start.x, start.y, Qt.LeftButton);
        mouseMove(testCase, start.x + 12, start.y, 20, Qt.LeftButton);
        verify(!taskLane.pinDragging);
        mouseRelease(testCase, start.x, start.y, Qt.LeftButton);

        compare(mutations, 0);
        compare(pinnedApps.pins, ["solo"]);
    }

    function test_externalPinChangeMidDragCancelsCleanly() {
        const alpha = taskLane.pinLauncherFor("alpha");
        const gamma = taskLane.pinLauncherFor("gamma");
        const start = centerInCase(alpha);
        const overGamma = centerInCase(gamma);

        mousePress(testCase, start.x, start.y, Qt.LeftButton);
        mouseMove(testCase, overGamma.x, overGamma.y, 20, Qt.LeftButton);
        verify(taskLane.pinDragging);

        currentConfig = baseConfig(["alpha", "beta", "gamma"]);
        waitForPins(["alpha", "beta", "gamma"]);
        verify(!taskLane.pinDragging);

        mouseRelease(testCase, overGamma.x, overGamma.y, Qt.LeftButton);
        compare(mutations, 0);
        compare(pinnedApps.pins, ["alpha", "beta", "gamma"]);
    }

    function test_dragReordersWithAnimationsAndScalingEnabled() {
        fakeBar.reducedMotion = false;
        taskLane.uiScale = 1.5;
        fakeBar.barHeight = 66;
        barSurface.height = 66;
        barSurface.y = 80;
        waitForPins(["alpha", "beta", "gamma", "delta"]);

        try {
            const alpha = taskLane.pinLauncherFor("alpha");
            const delta = taskLane.pinLauncherFor("delta");
            const target = centerInCase(delta);
            dragPin(alpha, target.x, target.y);

            compare(mutations, 1);
            compare(pinnedApps.pins, ["beta", "gamma", "delta", "alpha"]);
            compare(launches.length, 0);
        } finally {
            barSurface.height = 44;
            barSurface.y = 96;
        }
    }

    function test_moveToMethodHandlesBoundsAndNoOps() {
        verify(!pinnedApps.moveTo("missing", 0));
        verify(!pinnedApps.moveTo("alpha", 0));
        verify(!pinnedApps.moveTo("alpha", NaN));
        compare(mutations, 0);

        verify(pinnedApps.moveTo("alpha", 99));
        compare(pinnedApps.pins, ["beta", "gamma", "delta", "alpha"]);
        compare(mutations, 1);

        verify(pinnedApps.moveTo("alpha", -5));
        compare(pinnedApps.pins, ["alpha", "beta", "gamma", "delta"]);
        compare(mutations, 2);
    }
}
