import "../../qml/TipLogic.js" as TipLogic
import QtQuick
import QtTest

TestCase {
    function test_onlyCurrentTipIsDismissed() {
        const tips = [
            {
                "id": "dock-overlap",
                "eligible": true
            },
            {
                "id": "future-change",
                "eligible": true
            }
        ];
        compare(TipLogic.select(tips, []).id, "dock-overlap");
        compare(TipLogic.select(tips, ["dock-overlap"]).id, "future-change");
        compare(TipLogic.select(tips, ["dock-overlap", "future-change"]), null);
    }

    function test_dockNeedsVisibleBottomConflict() {
        const state = {
            "dockEnabled": true,
            "dockPosition": "bottom",
            "dockAutohide": false,
            "barPosition": "bottom",
            "workspaceMode": "floating",
            "fullscreenMode": 0,
            "screenName": "HDMI-A-2"
        };
        verify(TipLogic.dockOverlap(state));
        for (const changed of [
            {
                "dockEnabled": false
            },
            {
                "dockPosition": "left"
            },
            {
                "dockAutohide": true
            },
            {
                "barPosition": "top"
            },
            {
                "workspaceMode": "dwindle"
            },
            {
                "workspaceMode": "scrolling"
            },
            {
                "workspaceMode": ""
            },
            {
                "fullscreenMode": 1
            },
            {
                "fullscreenMode": 2
            },
            {
                "screenName": ""
            }
        ]) {
            const candidate = Object.assign({}, state, changed);
            verify(!TipLogic.dockOverlap(candidate), JSON.stringify(changed));
        }

        const allWorkspaceState = Object.assign({}, state, {
            "dockOnAllWorkspaces": true,
            "workspaceMode": "dwindle"
        });
        verify(TipLogic.dockOverlap(allWorkspaceState));
        verify(TipLogic.dockOverlap(Object.assign({}, allWorkspaceState, {
            "workspaceMode": ""
        })));
        verify(!TipLogic.dockOverlap(Object.assign({}, allWorkspaceState, {
            "dockAutohide": true
        })));
        verify(!TipLogic.dockOverlap(Object.assign({}, allWorkspaceState, {
            "fullscreenMode": 1
        })));
    }

    function test_dockChoicesUseSequentialValidatedCommands() {
        for (const position of ["left", "top", "right"]) {
            const legacyCommands = TipLogic.dockActionCommands(position);
            compare(JSON.stringify(legacyCommands), JSON.stringify([["omarchy", "dock", "position", position], ["omarchy", "dock", "autohide", "on"]]));
            const visibilityCommands = TipLogic.dockActionCommands(position, true);
            compare(JSON.stringify(visibilityCommands), JSON.stringify([["omarchy", "dock", "position", position], ["omarchy", "dock", "visibility", "hidden"]]));
        }
        compare(TipLogic.dockActionCommands("bottom").length, 0);
        compare(TipLogic.dockActionCommands("bottom", true).length, 0);
        compare(TipLogic.dockActionCommands("left; false").length, 0);
    }

    name: "TipLogic"
}
