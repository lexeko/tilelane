import QtQuick
import QtTest
import "../../qml/models"
import "../../qml/StatusWidgetLogic.js" as Logic

TestCase {
    id: testCase
    name: "StatusWidgetModel"

    QtObject {
        id: registry
        property var widgets: ({})
    }

    StatusWidgetModel {
        id: widgets
        registry: registry
    }

    Repeater {
        id: delegates
        model: widgets.model
        delegate: Item {
            required property string widgetId
            required property string settingsJson
            property bool panelOpen: false
        }
    }

    function init() {
        widgets.config = {};
        registry.widgets = {
            "test.first": {
                metadata: {
                    defaults: {
                        label: "Default"
                    }
                }
            },
            "test.second": {
                metadata: {}
            },
            "omarchy.menu": {},
            "omarchy.workspaces": {},
            "omarchy.indicators": {},
            "omarchy.tray": {}
        };
    }

    function ids() {
        const result = [];
        for (let i = 0; i < widgets.model.count; i++)
            result.push(widgets.model.get(i).widgetId);
        return result;
    }

    function test_configuredOrderAndCoreSurfaces() {
        widgets.config = {
            layout: {
                left: ["omarchy.menu", "omarchy.workspaces", "test.second"],
                center: ["omarchy.indicators",
                    {
                        id: "test.first",
                        label: "Custom"
                    }
                ],
                right: ["omarchy.tray", "not.installed", "test.second"]
            }
        };
        compare(ids(), ["test.second", "omarchy.tray", "test.first"]);
        compare(JSON.parse(widgets.model.get(2).settingsJson).label, "Custom");
        compare(widgets.model.get(2).presentation, "native");
    }

    function test_reorderingAndSettingsKeepInstancesAndOpenPanels() {
        widgets.config = {
            layout: {
                right: ["test.first", "test.second"]
            }
        };
        compare(delegates.count, 2);
        const first = delegates.itemAt(0);
        first.panelOpen = true;
        widgets.config = {
            layout: {
                right: ["test.second",
                    {
                        id: "test.first",
                        label: "Changed"
                    }
                ]
            }
        };
        compare(delegates.itemAt(1), first);
        verify(first.panelOpen);
        compare(JSON.parse(first.settingsJson).label, "Changed");
        widgets.config = {
            layout: {
                center: ["test.first"],
                right: ["test.second"]
            }
        };
        compare(delegates.itemAt(1), first);
        verify(first.panelOpen);
    }

    function test_clockFollowsInformationGroupWithoutReversingItems() {
        registry.widgets = {
            "omarchy.clock": {},
            "omarchy.keyboard-layout": {},
            "omarchy.weather": {},
            "omarchy.system-update": {},
            "omarchy.tray": {},
            "omarchy.power": {}
        };
        widgets.config = {
            layout: {
                center: ["omarchy.clock", "omarchy.keyboard-layout", "omarchy.weather", "omarchy.system-update"],
                right: ["omarchy.tray", "omarchy.power"]
            }
        };
        compare(ids(), ["omarchy.tray", "omarchy.power", "omarchy.keyboard-layout", "omarchy.weather", "omarchy.system-update", "omarchy.clock"]);
        compare(widgets.model.get(0).groupName, "controls");
        compare(widgets.model.get(2).groupName, "information");
        compare(widgets.model.get(5).groupName, "clock");
    }

    function test_stockOmarchyLayoutLoadsCenterEndAndKeepsClockLast() {
        registry.widgets = {
            "omarchy.menu": {},
            "omarchy.workspaces": {},
            "omarchy.indicators": {},
            "omarchy.clock": {},
            "omarchy.elsewhen": {},
            "omarchy.weather": {},
            "omarchy.system-update": {},
            "omarchy.tray": {},
            "omarchy.keyboard-layout": {},
            "omarchy.agents": {},
            "omarchy.bluetooth": {},
            "omarchy.network": {},
            "omarchy.audio": {},
            "omarchy.monitor": {},
            "omarchy.power": {}
        };
        widgets.config = {
            layout: {
                left: [
                    {
                        id: "omarchy.menu"
                    },
                    {
                        id: "omarchy.workspaces"
                    }
                ],
                centerBegin: [
                    {
                        id: "omarchy.indicators",
                        items: ["Dnd", "NightLight"]
                    }
                ],
                center: [
                    {
                        id: "omarchy.clock",
                        format: "dddd HH:mm"
                    }
                ],
                centerEnd: [
                    {
                        id: "omarchy.elsewhen",
                        cities: ["Tokyo"]
                    },
                    {
                        id: "omarchy.weather"
                    },
                    {
                        id: "omarchy.system-update",
                        interval: 900
                    }
                ],
                right: [
                    {
                        id: "omarchy.tray"
                    },
                    {
                        id: "omarchy.keyboard-layout"
                    },
                    {
                        id: "omarchy.agents"
                    },
                    {
                        id: "omarchy.bluetooth"
                    },
                    {
                        id: "omarchy.network"
                    },
                    {
                        id: "omarchy.audio"
                    },
                    {
                        id: "omarchy.monitor"
                    },
                    {
                        id: "omarchy.power"
                    }
                ]
            }
        };
        compare(ids(), ["omarchy.tray", "omarchy.keyboard-layout", "omarchy.agents", "omarchy.bluetooth", "omarchy.network", "omarchy.audio", "omarchy.monitor", "omarchy.power", "omarchy.elsewhen", "omarchy.weather", "omarchy.system-update", "omarchy.clock"]);
        compare(widgets.model.get(0).groupName, "controls");
        compare(widgets.model.get(7).groupName, "controls");
        compare(widgets.model.get(8).groupName, "information");
        compare(widgets.model.get(9).groupName, "information");
        compare(widgets.model.get(10).groupName, "information");
        compare(widgets.model.get(11).groupName, "clock");
        compare(JSON.parse(widgets.model.get(8).settingsJson).cities, ["Tokyo"]);
        compare(JSON.parse(widgets.model.get(11).settingsJson).format, "dddd HH:mm");
        compare(Logic.widgetSettings(widgets.config, "omarchy.indicators").items, ["Dnd", "NightLight"]);
        compare(Logic.widgetSettings(widgets.config, "omarchy.system-update").interval, 900);
    }

    function test_centerSectionsOrderDeduplicateAndPreserveInstances() {
        registry.widgets = {
            "omarchy.clock": {},
            "omarchy.indicators": {},
            "test.begin": {
                metadata: {
                    defaults: {
                        label: "BeginDefault"
                    }
                }
            },
            "test.middle": {
                metadata: {}
            },
            "test.end": {
                metadata: {}
            },
            "omarchy.tray": {}
        };
        widgets.config = {
            layout: {
                centerBegin: ["omarchy.indicators",
                    {
                        id: "test.begin",
                        label: "BeginCustom"
                    }
                ],
                center: ["omarchy.clock", "test.middle"],
                centerEnd: ["test.begin", "test.end"],
                right: ["omarchy.tray"]
            }
        };
        compare(ids(), ["omarchy.tray", "test.begin", "test.middle", "test.end", "omarchy.clock"]);
        compare(widgets.model.get(0).groupName, "controls");
        compare(widgets.model.get(1).groupName, "information");
        compare(widgets.model.get(2).groupName, "information");
        compare(widgets.model.get(3).groupName, "information");
        compare(widgets.model.get(4).groupName, "clock");
        compare(JSON.parse(widgets.model.get(1).settingsJson).label, "BeginCustom");

        const beginDelegate = delegates.itemAt(1);
        beginDelegate.panelOpen = true;
        widgets.config = {
            layout: {
                centerBegin: ["omarchy.indicators"],
                center: ["omarchy.clock", "test.middle"],
                centerEnd: ["test.end", "test.begin"],
                right: ["omarchy.tray"]
            }
        };
        compare(ids(), ["omarchy.tray", "test.middle", "test.end", "test.begin", "omarchy.clock"]);
        compare(delegates.itemAt(3), beginDelegate);
        verify(beginDelegate.panelOpen);
    }

    function test_registryInstallDisableAndConfigRemoval() {
        widgets.config = {
            layout: {
                right: ["test.first", "new.plugin"]
            }
        };
        compare(ids(), ["test.first"]);
        const first = delegates.itemAt(0);
        registry.widgets = {
            "test.first": {
                metadata: {}
            },
            "new.plugin": {
                metadata: {}
            }
        };
        compare(ids(), ["test.first", "new.plugin"]);
        compare(delegates.itemAt(0), first);
        registry.widgets = {
            "new.plugin": {
                metadata: {}
            }
        };
        compare(ids(), ["new.plugin"]);
        widgets.config = {
            layout: {
                right: []
            }
        };
        compare(ids(), []);
    }

    function test_multipleInstancesOnlyWhenSupported() {
        registry.widgets = {
            "test.first": {
                metadata: {
                    allowMultiple: true
                }
            },
            "test.second": {
                metadata: {}
            }
        };
        widgets.config = {
            layout: {
                right: ["test.first", "test.first", "test.second", "test.second"]
            }
        };
        compare(ids(), ["test.first", "test.first", "test.second"]);
        verify(widgets.model.get(0).key !== widgets.model.get(1).key);
    }

    function test_manifestUsesDeclaredEntryPointAndRejectsInvalidPaths() {
        compare(Logic.manifestEntryPoint('{"entryPoints":{"barWidget":"ui/Custom.qml"}}'), "ui/Custom.qml");
        compare(Logic.manifestEntryPoint('{"entryPoints":{"panel":"Panel.qml"}}'), "");
        compare(Logic.manifestEntryPoint('{"entryPoints":{"barWidget":"../Other.qml"}}'), "");
        compare(Logic.manifestEntryPoint('{"entryPoints":{"barWidget":"%2e%2e/Other.qml"}}'), "");
        compare(Logic.manifestEntryPoint('broken JSON'), "");
    }

    function test_traySectionPartitioningDeduplicationAndClockGuard() {
        registry.widgets = {
            "omarchy.clock": {},
            "omarchy.tray": {},
            "omarchy.audio": {},
            "omarchy.weather": {},
            "omarchy.system-update": {}
        };
        widgets.config = {
            layout: {
                right: ["omarchy.tray", "omarchy.audio"],
                tray: ["omarchy.tray",
                    {
                        id: "omarchy.weather",
                        units: "metric"
                    },
                    "omarchy.audio", "omarchy.clock",
                    {
                        id: "omarchy.system-update",
                        interval: 600
                    }
                ]
            }
        };
        compare(ids(), ["omarchy.tray", "omarchy.audio", "omarchy.clock"]);
        compare(widgets.model.get(0).movable, true);
        compare(widgets.model.get(2).groupName, "clock");
        compare(widgets.model.get(2).movable, false);
        compare(widgets.trayModel.count, 2);
        compare(widgets.trayModel.get(0).widgetId, "omarchy.weather");
        compare(widgets.trayModel.get(0).section, "tray");
        compare(widgets.trayModel.get(0).sectionIndex, 1);
        compare(widgets.trayModel.get(1).widgetId, "omarchy.system-update");
        compare(widgets.trayModel.get(1).sectionIndex, 4);
        compare(Logic.widgetSettings(widgets.config, "omarchy.weather").units, "metric");
        verify(Logic.hasConfiguredWidget(widgets.config, registry.widgets, "omarchy.system-update"));
        verify(!Logic.hasConfiguredWidget(widgets.config, registry.widgets, "omarchy.dropbox"));
    }

    function test_moveEntryPreservesStandardLayoutSettingsAndEnforcesGuards() {
        const config = {
            bar: {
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
                    center: [
                        {
                            id: "omarchy.indicators"
                        },
                        {
                            id: "omarchy.clock",
                            format: "h:mm AP"
                        },
                        {
                            id: "omarchy.elsewhen",
                            globeEnabled: true
                        },
                        {
                            id: "omarchy.weather"
                        }
                    ],
                    right: [
                        {
                            id: "omarchy.tray",
                            pinned: ["discord"]
                        },
                        {
                            id: "omarchy.audio"
                        },
                        {
                            id: "omarchy.power",
                            showPercentage: false
                        }
                    ]
                }
            }
        };

        // Reorder within right preserves settings and skipped sections.
        verify(Logic.moveEntry(config, {
            from: {
                section: "right",
                index: 2,
                widgetId: "omarchy.power"
            },
            to: {
                section: "right",
                index: 1
            }
        }));
        compare(config.bar.layout.right.map(Logic.entryId), ["omarchy.tray", "omarchy.power", "omarchy.audio"]);
        compare(config.bar.layout.right[1].showPercentage, false);
        compare(config.bar.layout.right[0].pinned, ["discord"]);

        // Move across groups (right -> center) without touching clock or indicators.
        verify(Logic.moveEntry(config, {
            from: {
                section: "right",
                index: 2,
                widgetId: "omarchy.audio"
            },
            to: {
                section: "center",
                index: 2
            }
        }));
        compare(config.bar.layout.center.map(Logic.entryId), ["omarchy.indicators", "omarchy.clock", "omarchy.audio", "omarchy.elsewhen", "omarchy.weather"]);
        compare(config.bar.layout.center[1].format, "h:mm AP");

        // Move into tray (creates tray section if absent) and back out.
        verify(Logic.moveEntry(config, {
            from: {
                section: "center",
                index: 3,
                widgetId: "omarchy.elsewhen"
            },
            to: {
                section: "tray",
                index: -1
            }
        }));
        compare(config.bar.layout.tray.map(Logic.entryId), ["omarchy.elsewhen"]);
        compare(config.bar.layout.tray[0].globeEnabled, true);

        verify(Logic.moveEntry(config, {
            from: {
                section: "tray",
                index: 0,
                widgetId: "omarchy.elsewhen"
            },
            to: {
                section: "right",
                index: 2
            }
        }));
        compare(config.bar.layout.tray.length, 0);
        compare(config.bar.layout.right.map(Logic.entryId), ["omarchy.tray", "omarchy.power", "omarchy.elsewhen"]);

        // Clock is never movable.
        verify(!Logic.moveEntry(config, {
            from: {
                section: "center",
                index: 1,
                widgetId: "omarchy.clock"
            },
            to: {
                section: "right",
                index: 0
            }
        }));

        // Tray cannot move into its own drawer.
        verify(!Logic.moveEntry(config, {
            from: {
                section: "right",
                index: 0,
                widgetId: "omarchy.tray"
            },
            to: {
                section: "tray",
                index: 0
            }
        }));

        // Stale index or mismatched id is rejected cleanly.
        verify(!Logic.moveEntry(config, {
            from: {
                section: "right",
                index: 0,
                widgetId: "omarchy.power"
            },
            to: {
                section: "right",
                index: 2
            }
        }));

        // No-op move returns false.
        verify(!Logic.moveEntry(config, {
            from: {
                section: "right",
                index: 1,
                widgetId: "omarchy.power"
            },
            to: {
                section: "right",
                index: 2
            }
        }));

        // No new bar keys introduced.
        compare(Object.keys(config.bar).sort(), ["id", "layout"]);
    }

    function test_dropRoomRespectsHiddenWidgetsGroupBoundaryAndTrayZone() {
        const bars = [
            {
                key: "a:0",
                widgetId: "a",
                groupName: "controls",
                section: "right",
                sectionIndex: 0
            },
            {
                key: "hidden:0",
                widgetId: "hidden",
                groupName: "controls",
                section: "right",
                sectionIndex: 1
            },
            {
                key: "b:0",
                widgetId: "b",
                groupName: "controls",
                section: "right",
                sectionIndex: 2
            },
            {
                key: "c:0",
                widgetId: "c",
                groupName: "information",
                section: "centerEnd",
                sectionIndex: 0
            },
            {
                key: "omarchy.clock:0",
                widgetId: "omarchy.clock",
                groupName: "clock",
                section: "center",
                sectionIndex: 0
            }
        ];
        const drawn = {
            "a:0": true,
            "b:0": true,
            "c:0": true,
            "omarchy.clock:0": true
        };

        // Dragging `a` before `b` collapses across hidden widget to home.
        const sameVisualPlace = Logic.dropRoom({
            key: "b:0",
            zone: "bar",
            groupName: "controls",
            section: "right",
            sectionIndex: 2,
            after: false
        }, {
            key: "a:0",
            widgetId: "a",
            zone: "bar",
            groupName: "controls",
            section: "right",
            sectionIndex: 0
        }, bars, [], drawn);
        verify(sameVisualPlace.home);

        // Dragging `b` across group gap before `c` is NOT home; moves into information.
        const acrossGroup = Logic.dropRoom({
            key: "c:0",
            zone: "bar",
            groupName: "information",
            section: "centerEnd",
            sectionIndex: 0,
            after: false
        }, {
            key: "b:0",
            widgetId: "b",
            zone: "bar",
            groupName: "controls",
            section: "right",
            sectionIndex: 2
        }, bars, [], drawn);
        verify(!acrossGroup.home);
        compare(acrossGroup.groupName, "information");
        compare(acrossGroup.targetSection, "centerEnd");
        compare(acrossGroup.targetSectionIndex, 0);
        compare(Logic.shareKey(acrossGroup), "bar:information:3");

        // Clock drop target is rejected back to home.
        const ontoClock = Logic.dropRoom({
            key: "omarchy.clock:0",
            zone: "bar",
            groupName: "clock",
            section: "center",
            sectionIndex: 0,
            after: true
        }, {
            key: "b:0",
            widgetId: "b",
            zone: "bar",
            groupName: "controls",
            section: "right",
            sectionIndex: 2
        }, bars, [], drawn);
        verify(ontoClock.home);

        // Tray drop zone leaves left part of chevron for bar drops and drawer for tray drops.
        const zone = Logic.trayDropZone({
            x: 124,
            width: 30
        }, {
            x: 100,
            width: 54
        }, 24);
        compare(Logic.trayDropTarget([], zone, 110, "a:0"), null);
        const insideTray = Logic.trayDropTarget([], zone, 130, "a:0");
        verify(!!insideTray);
        compare(insideTray.zone, "tray");

        // Room length distribution sums exactly to rounded extent.
        const shares = Logic.fadeShares({
            "bar:controls:0": 0.65,
            "bar:controls:2": 0.35
        }, "bar:controls:2", 0.25);
        const lengths = Logic.roomLengths(29, shares);
        compare((lengths["bar:controls:0"] || 0) + (lengths["bar:controls:2"] || 0), 29);
    }
}
