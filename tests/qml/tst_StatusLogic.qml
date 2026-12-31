import QtQuick
import QtTest
import "../../qml/StatusLogic.js" as StatusLogic

TestCase {
    name: "StatusLogic"

    function test_fractionClampsInvalidAndOutOfRangeValues() {
        compare(StatusLogic.clampFraction(-1), 0);
        compare(StatusLogic.clampFraction(2), 1);
        compare(StatusLogic.clampFraction("bad"), 0);
        compare(StatusLogic.clampFraction(0.42), 0.42);
    }

    function test_wifiStrengthUsesStableFiveStepRing() {
        compare(StatusLogic.wifiIcon(false, 1), "󰤮");
        compare(StatusLogic.wifiIcon(true, 0), "󰤯");
        compare(StatusLogic.wifiIcon(true, 0.41), "󰤢");
        compare(StatusLogic.wifiIcon(true, 1), "󰤨");
    }

    function test_batteryIconSeparatesChargingAndThresholdStates() {
        compare(StatusLogic.batteryIcon(false, 0.5, false, false, false), "");
        compare(StatusLogic.batteryIcon(true, 0.5, false, false, false), "󰁿");
        compare(StatusLogic.batteryIcon(true, 0.5, true, false, false), "󰂉");
        compare(StatusLogic.batteryIcon(true, 0.5, true, false, true), "󰁿");
        compare(StatusLogic.batteryIcon(true, 1, true, true, false), "󰂅");
    }

    function test_trayFilterPreservesSourceOrder() {
        const first = {
            "id": "first",
            "status": 1
        };
        const passive = {
            "id": "passive",
            "status": 0
        };
        const last = {
            "id": "last",
            "status": 2
        };
        const result = StatusLogic.activeTrayItems([first, null, passive, last], 0);
        compare(result.length, 2);
        compare(result[0].id, "first");
        compare(result[1].id, "last");
    }

    function test_trayFilterExcludesNativeOwnedItems() {
        const result = StatusLogic.activeTrayItems([
            {
                "id": "dropbox-client-123",
                "status": 1
            },
            {
                "id": "chat",
                "title": "Chat",
                "status": 1
            }
        ], 0, ["dropbox"]);
        compare(result.length, 1);
        compare(result[0].id, "chat");
    }

    function test_trayBucketsAndTogglePersistStandardSettings() {
        const items = [
            {
                "id": "app/first",
                "title": "First App",
                "status": 1
            },
            {
                "id": "app/second",
                "tooltipTitle": "Second Tooltip",
                "status": 1
            },
            {
                "id": "app/third",
                "status": 1
            }
        ];
        compare(StatusLogic.trayDisplayName(items[0]), "First App");
        compare(StatusLogic.trayDisplayName(items[1]), "Second Tooltip");
        compare(StatusLogic.trayDisplayName(items[2]), "third");

        const buckets = StatusLogic.trayBuckets(items, 0, [], ["app/third", "app/first"], ["app/second"]);
        compare(buckets.all.length, 3);
        compare(buckets.pinned.map(function (i) {
            return i.id;
        }), ["app/third", "app/first"]);
        compare(buckets.drawer.length, 0);
        compare(buckets.hidden.map(function (i) {
            return i.id;
        }), ["app/second"]);

        // Pinning a hidden item removes it from hidden.
        const pinned = StatusLogic.toggleTrayPin(["app/first"], ["app/second"], "app/second");
        compare(pinned.pinned, ["app/first", "app/second"]);
        compare(pinned.hidden, []);

        // Hiding a pinned item removes it from pinned.
        const hidden = StatusLogic.toggleTrayHide(pinned.pinned, pinned.hidden, "app/first");
        compare(hidden.pinned, ["app/second"]);
        compare(hidden.hidden, ["app/first"]);

        // Persisting updates omarchy.tray in standard bar.layout without adding keys.
        const config = {
            bar: {
                layout: {
                    right: ["omarchy.tray", "omarchy.audio"]
                }
            }
        };
        verify(StatusLogic.updateTraySettings(config, hidden.pinned, hidden.hidden));
        compare(config.bar.layout.right[0].id, "omarchy.tray");
        compare(config.bar.layout.right[0].pinned, ["app/second"]);
        compare(config.bar.layout.right[0].hidden, ["app/first"]);
        verify(!StatusLogic.updateTraySettings(config, hidden.pinned, hidden.hidden));

        // Direct drag pin-at-index, reorder, and unpin.
        const pinStart = StatusLogic.pinTrayItemAt(["app/second"], ["app/first"], "app/first", 0);
        compare(pinStart.pinned, ["app/first", "app/second"]);
        compare(pinStart.hidden, []);

        const reordered = StatusLogic.pinTrayItemAt(pinStart.pinned, pinStart.hidden, "app/second", 0);
        compare(reordered.pinned, ["app/second", "app/first"]);

        const unpinned = StatusLogic.unpinTrayItem(reordered.pinned, reordered.hidden, "app/second");
        compare(unpinned.pinned, ["app/first"]);
    }
}
