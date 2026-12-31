import QtQuick
import QtTest
import "../../qml/WorkspaceLogic.js" as WorkspaceLogic

TestCase {
    name: "WorkspaceLogic"

    function test_defaultAndLiveWorkspaceIdsAreBoundedAndSorted() {
        const values = [
            {
                "id": 8
            },
            {
                "id": -99
            },
            {
                "id": 3
            },
            {
                "id": 11
            }
        ];
        compare(WorkspaceLogic.workspaceIds(values, 5), [1, 2, 3, 4, 5, 8, 11]);
        compare(WorkspaceLogic.validId("7"), 7);
        compare(WorkspaceLogic.validId(0), 0);
        compare(WorkspaceLogic.validId("bad"), 0);
        compare(WorkspaceLogic.validId(11), 11);
        compare(WorkspaceLogic.validId(2.5), 0);
        compare(WorkspaceLogic.validId(Infinity), 0);
        compare(WorkspaceLogic.validId(2147483648), 0);
    }

    function test_monitorListsUseTheirOwnBlock() {
        const values = [
            {
                id: 1,
                monitor: {
                    name: "eDP-1"
                }
            },
            {
                id: 12,
                monitor: {
                    name: "DP-1"
                }
            },
            {
                id: 18,
                monitor: {
                    name: "DP-1"
                }
            },
            {
                id: 20,
                monitor: {
                    name: "DP-1"
                }
            },
            {
                id: 27,
                monitor: {
                    name: "DP-2"
                }
            },
            {
                id: -99,
                monitor: {
                    name: "DP-1"
                }
            }
        ];
        compare(WorkspaceLogic.monitorWorkspaceIds(values, 5, 0, "eDP-1"), [1, 2, 3, 4, 5]);
        compare(WorkspaceLogic.monitorWorkspaceIds(values, 5, 1, "DP-1"), [11, 12, 13, 14, 15, 18, 20]);
        compare(WorkspaceLogic.monitorWorkspaceIds(values, 5, 2, "DP-2"), [21, 22, 23, 24, 25, 27]);
        compare(WorkspaceLogic.monitorWorkspaceIds(values, 5, 1, ""), []);
        compare(WorkspaceLogic.records(values, 12, 5).map(record => record.id), [1, 2, 3, 4, 5, 12, 18, 20, 27]);
    }

    function test_labelsKeepGlobalIdsSeparate() {
        compare([1, 10, 11, 12, 20, 21, 30].map(WorkspaceLogic.label), ["1", "10", "1", "2", "10", "1", "10"]);
        compare(WorkspaceLogic.label(0), "");
        compare(WorkspaceLogic.label(-99), "");
    }

    function test_savedBlocksSurviveGuestWorkspacesAndConnectorChanges() {
        const blocks = WorkspaceLogic.parseBlocks("0\teDP-1\tLaptop\n2\tDP-7\tExternal\ninvalid\tDP-2\tBad\n-1\tDP-3\tBad\n1.5\tDP-4\tBad\n9999999999\tDP-5\tBad\n1\t\tMissing\n");
        compare(blocks, {
            "eDP-1": 0,
            "DP-7": 2
        });
        const values = [
            {
                id: 31,
                active: true,
                monitor: {
                    name: "DP-7"
                }
            }
        ];
        compare(WorkspaceLogic.monitorBlock(blocks, values, "DP-7"), 2);
        compare(WorkspaceLogic.monitorWorkspaceIds(values, 5, 2, "DP-7"), [21, 22, 23, 24, 25, 31]);
        compare(WorkspaceLogic.monitorBlock({}, values, "DP-7"), 3);
        compare(WorkspaceLogic.monitorBlock({}, [], "DP-7"), 0);
        compare(WorkspaceLogic.parseBlocks(""), {});
    }

    function test_unpluggedWorkspacesAreListedOnlyOnTheirCurrentMonitor() {
        const guest = {
            id: 23,
            active: true,
            monitor: {
                name: "DP-1"
            }
        };
        compare(WorkspaceLogic.monitorWorkspaceIds([guest], 5, 1, "DP-1"), [11, 12, 13, 14, 15, 23]);
        guest.monitor = {
            name: "DP-2"
        };
        compare(WorkspaceLogic.monitorWorkspaceIds([guest], 5, 1, "DP-1"), [11, 12, 13, 14, 15]);
        compare(WorkspaceLogic.monitorWorkspaceIds([guest], 5, 2, "DP-2"), [21, 22, 23, 24, 25]);
    }

    function test_ownWorkspaceActivationUsesMonitorAwareOmarchyHelper() {
        compare(WorkspaceLogic.focusCommand(11, 1, "DP-1"), 'o.workspaces.focus(1, "DP-1")');
        compare(WorkspaceLogic.focusCommand(20, 1, "DP-1"), 'o.workspaces.focus(10, "DP-1")');
        compare(WorkspaceLogic.focusCommand(2, 0, "eDP-1"), 'o.workspaces.focus(2, "eDP-1")');
        compare(WorkspaceLogic.focusCommand(23, 1, "DP-1"), 'hl.dsp.focus({ workspace = "23" })');
        compare(WorkspaceLogic.focusCommand(11, 1, 'DP-"1'), 'o.workspaces.focus(1, "DP-\\"1")');
        compare(WorkspaceLogic.focusCommand(-1, 1, "DP-1"), "");
        compare(WorkspaceLogic.focusCommand(11, 1, ""), "");
    }

    function test_recordsPreserveEventBackedState() {
        const records = WorkspaceLogic.records([
            {
                "id": 2,
                "name": "work",
                "active": true,
                "urgent": true,
                "hasFullscreen": true,
                "monitor": {
                    "name": "DP-1"
                },
                "toplevels": {
                    "values": [
                        {}
                    ]
                }
            }
        ], 2, 2);
        compare(records.length, 2);
        verify(records[1].focused);
        verify(records[1].active);
        verify(records[1].urgent);
        verify(records[1].fullscreen);
        verify(records[1].occupied);
        compare(records[1].monitorName, "DP-1");
        verify(WorkspaceLogic.sameRecord(records[1], records[1]));
    }

    function monitorWorkspaces() {
        return [
            {
                "id": 1,
                "active": true,
                "focused": true,
                "monitor": {
                    "name": "eDP-1"
                }
            },
            {
                "id": 2,
                "active": false,
                "focused": false,
                "monitor": {
                    "name": "eDP-1"
                }
            },
            {
                "id": 3,
                "active": true,
                "focused": false,
                "monitor": {
                    "name": "DP-1"
                }
            }
        ];
    }

    function test_monitorIndicatorsIgnoreFocusChanges() {
        const values = monitorWorkspaces();
        compare(WorkspaceLogic.activeIdForMonitor(values, "eDP-1"), 1);
        compare(WorkspaceLogic.activeIdForMonitor(values, "DP-1"), 3);
        values[0].focused = false;
        values[2].focused = true;
        compare(WorkspaceLogic.activeIdForMonitor(values, "eDP-1"), 1);
        compare(WorkspaceLogic.activeIdForMonitor(values, "DP-1"), 3);
    }

    function test_workspaceChangeOnlyUpdatesItsMonitor() {
        const values = monitorWorkspaces();
        values[0].active = false;
        values[1].active = true;
        compare(WorkspaceLogic.activeIdForMonitor(values, "eDP-1"), 2);
        compare(WorkspaceLogic.activeIdForMonitor(values, "DP-1"), 3);
    }

    function test_monitorReassignmentAndRemoval() {
        const values = monitorWorkspaces();
        values[0].monitor = {
            "name": "DP-1"
        };
        values[2].monitor = {
            "name": "eDP-1"
        };
        compare(WorkspaceLogic.activeIdForMonitor(values, "eDP-1"), 3);
        compare(WorkspaceLogic.activeIdForMonitor(values, "DP-1"), 1);
        values[2].monitor = null;
        compare(WorkspaceLogic.activeIdForMonitor(values, "eDP-1"), 0);
        compare(WorkspaceLogic.activeIdForMonitor(values, "DP-1"), 1);
        compare(WorkspaceLogic.activeIdForMonitor(values, "FALLBACK"), 0);
        compare(WorkspaceLogic.activeIdForMonitor(values, ""), 0);
        compare(WorkspaceLogic.activeIdForMonitor(null, "DP-1"), 0);
    }

    function test_canActivateAllowsOwnBlockSlotsUpToTenAndGuests() {
        const dpIds = [11, 12, 13, 14, 15, 23];
        verify(WorkspaceLogic.canActivate(11, 1, dpIds));
        verify(WorkspaceLogic.canActivate(16, 1, dpIds));
        verify(WorkspaceLogic.canActivate(20, 1, dpIds));
        verify(WorkspaceLogic.canActivate(23, 1, dpIds));
        verify(!WorkspaceLogic.canActivate(2, 1, dpIds));
        verify(!WorkspaceLogic.canActivate(21, 1, dpIds));
        verify(!WorkspaceLogic.canActivate(0, 1, dpIds));
        verify(!WorkspaceLogic.canActivate(11, 1, []));
    }

    function test_nextWorkspaceIdFollowsHighestOccupiedSlotOnActiveMonitor() {
        compare(WorkspaceLogic.nextWorkspaceId([], 1, 0), 0);
        compare(WorkspaceLogic.nextWorkspaceId([1], 0, 0), 0);
        compare(WorkspaceLogic.nextWorkspaceId([1], 2, 0), 0);
        compare(WorkspaceLogic.nextWorkspaceId([1], 1, 0), 2);
        compare(WorkspaceLogic.nextWorkspaceId([1, 2], 1, 0), 3);
        compare(WorkspaceLogic.nextWorkspaceId([1, 3], 3, 0), 4);
        compare(WorkspaceLogic.nextWorkspaceId([1, 2, 3, 4, 5], 5, 0), 6);
        compare(WorkspaceLogic.nextWorkspaceId([1, 10], 10, 0), 2);
        compare(WorkspaceLogic.nextWorkspaceId([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], 10, 0), 0);
        compare(WorkspaceLogic.nextWorkspaceId([11, 12], 12, 1), 13);
        compare(WorkspaceLogic.nextWorkspaceId([11, 12], 13, 1), 0);
        compare(WorkspaceLogic.nextWorkspaceId([12, 23], 12, 1), 13);
        compare(WorkspaceLogic.nextWorkspaceId([23], 23, 1), 11);
    }

    function test_workspaceSlotStateTracksCreateAndActiveEmptyModes() {
        compare(WorkspaceLogic.workspaceSlotState([], 1, 0), {
            mode: "none",
            id: 0
        });
        compare(WorkspaceLogic.workspaceSlotState([1], 0, 0), {
            mode: "none",
            id: 0
        });
        compare(WorkspaceLogic.workspaceSlotState([1], 1, 0), {
            mode: "create",
            id: 2
        });
        compare(WorkspaceLogic.workspaceSlotState([1], 2, 0), {
            mode: "active-empty",
            id: 2
        });
        compare(WorkspaceLogic.workspaceSlotState([1, 2], 4, 0), {
            mode: "active-empty",
            id: 4
        });
        compare(WorkspaceLogic.workspaceSlotState([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], 10, 0), {
            mode: "none",
            id: 0
        });
        compare(WorkspaceLogic.workspaceSlotState([11, 12], 12, 1), {
            mode: "create",
            id: 13
        });
        compare(WorkspaceLogic.workspaceSlotState([11, 12], 13, 1), {
            mode: "active-empty",
            id: 13
        });
    }

    function test_compactPlanSkipsActiveEmptySlotAndCompactsGapsOnLeave() {
        compare(WorkspaceLogic.compactPlan([], 1, 0), null);
        compare(WorkspaceLogic.compactPlan([1, 2, 3], 2, 0), null);
        // Active on empty workspace 2: keep 2 reserved until the user leaves.
        compare(WorkspaceLogic.compactPlan([1, 3], 2, 0), null);
        // Leaving workspace 2 for 1 or 3 compacts 3 -> 2.
        compare(WorkspaceLogic.compactPlan([1, 3], 1, 0), {
            moves: [[3, 2]],
            targets: {
                "3": 2
            },
            key: "3>2"
        });
        compare(WorkspaceLogic.compactPlan([1, 3], 3, 0), {
            moves: [[3, 2]],
            targets: {
                "3": 2
            },
            key: "3>2"
        });
        // Active on empty workspace 1: keep 1 reserved until the user leaves.
        compare(WorkspaceLogic.compactPlan([2, 3], 1, 0), null);
        compare(WorkspaceLogic.compactPlan([2, 3], 2, 0), {
            moves: [[2, 1], [3, 2]],
            targets: {
                "2": 1,
                "3": 2
            },
            key: "2>1,3>2"
        });
        // Active on empty workspace 2 with another inactive gap at 4 compacts 5 -> 4 only.
        compare(WorkspaceLogic.compactPlan([1, 3, 5], 2, 0), {
            moves: [[5, 4]],
            targets: {
                "5": 4
            },
            key: "5>4"
        });
        // Per-monitor block isolation ignores guest workspaces from other blocks.
        compare(WorkspaceLogic.compactPlan([11, 13, 23], 11, 1), {
            moves: [[13, 12]],
            targets: {
                "13": 12
            },
            key: "13>12"
        });
        compare(WorkspaceLogic.compactPlan([23], 23, 1), null);
    }
}
