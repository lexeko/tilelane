pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    required property string widgetId
    required property string presentation
    property var settings: ({})
    property var bar: null
    property var registry: null
    property real uiScale: 1
    property real rightHitPadding: 0
    property bool compact: false
    property string screenName: ""
    property bool excludeDropbox: false
    property bool dragPressed: false
    property bool hasTrayWidgets: false
    property real hostedSectionWidth: 0
    property bool traySectionDragActive: false
    property bool traySectionPopoutOpen: false
    property bool trayDropInto: false
    readonly property var item: componentLoader.item
    readonly property var widgetItem: item
    readonly property bool panelOpened: !!widgetItem && widgetItem.opened === true

    implicitWidth: widgetItem && widgetItem.visible ? widgetItem.implicitWidth : 0
    implicitHeight: widgetItem ? widgetItem.implicitHeight : uiScale * 32
    width: implicitWidth
    height: implicitHeight
    Loader {
        id: componentLoader
        anchors.fill: parent
        sourceComponent: {
            switch (root.presentation) {
            case "panel":
                return panelComponent;
            case "power":
                return powerComponent;
            case "clock":
                return clockComponent;
            case "tray":
                return trayComponent;
            case "text":
            case "weather":
                return statusComponent;
            default:
                return nativeComponent;
            }
        }
    }

    function activate(button) {
        return !!widgetItem && typeof widgetItem.activate === "function" && widgetItem.activate(button);
    }

    function setHeldButton(button) {
        if (!widgetItem || !("nativeHintTarget" in widgetItem))
            return;
        const target = widgetItem.nativeHintTarget;
        if (target && "heldButtons" in target)
            target.heldButtons = button;
    }

    function nativeState() {
        const state = widgetItem && typeof widgetItem.nativeState === "function" ? widgetItem.nativeState() : {};
        state.present = true;
        state.configured = true;
        state.visible = visible && width > 0;
        return state;
    }

    Component {
        id: panelComponent
        PanelControl {
            moduleName: root.widgetId
            registry: root.registry
            settings: root.settings
            bar: root.bar
            uiScale: root.uiScale
            rightHitPadding: root.rightHitPadding
            dragPressed: root.dragPressed
        }
    }

    Component {
        id: powerComponent
        PowerControl {
            bar: root.bar
            barWidgetRegistry: root.registry
            nativeSettings: root.settings
            uiScale: root.uiScale
            rightHitPadding: root.rightHitPadding
            dragPressed: root.dragPressed
        }
    }

    Component {
        id: clockComponent
        Clock {
            bar: root.bar
            barWidgetRegistry: root.registry
            nativeSettings: root.settings
            format: String(root.settings.format || "h:mm AP")
            screenName: root.screenName
            uiScale: root.uiScale
            rightHitPadding: root.rightHitPadding
        }
    }

    Component {
        id: trayComponent
        TrayArea {
            bar: root.bar
            settings: root.settings
            excludedItemNames: root.excludeDropbox ? ["dropbox"] : []
            maximumDrawerExtent: root.uiScale * (root.compact ? 120 : 300)
            uiScale: root.uiScale
            dragPressed: root.dragPressed
            hasTrayWidgets: root.hasTrayWidgets
            hostedSectionWidth: root.hostedSectionWidth
            traySectionDragActive: root.traySectionDragActive
            traySectionPopoutOpen: root.traySectionPopoutOpen
            trayDropInto: root.trayDropInto
        }
    }

    Component {
        id: statusComponent
        NativeStatusItem {
            moduleName: root.widgetId
            presentation: root.presentation === "text" ? "text" : "icon"
            fallbackEntryPoint: root.presentation === "text" ? "KeyboardLayout.qml" : "BarWidget.qml"
            registry: root.registry
            settings: root.settings
            bar: root.bar
            uiScale: root.uiScale
            rightHitPadding: root.rightHitPadding
            dragPressed: root.dragPressed
        }
    }

    Component {
        id: nativeComponent
        NativeWidget {
            moduleName: root.widgetId
            sharedHost: root.widgetId === "omarchy.system-update" && root.bar && "systemUpdateHost" in root.bar ? root.bar.systemUpdateHost : null
            registry: root.registry
            settings: root.settings
            bar: root.bar
            uiScale: root.uiScale
            rightHitPadding: root.rightHitPadding
            dragPressed: root.dragPressed
            fallbackEntryPoint: root.widgetId === "omarchy.dropbox" ? "Panel.qml" : root.widgetId === "omarchy.system-update" ? "SystemUpdate.qml" : ""
        }
    }
}
