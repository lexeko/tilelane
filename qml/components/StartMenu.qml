pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../HintLogic.js" as HintLogic
import "../StartLogic.js" as StartLogic
import "../models"
import qs.Commons as Commons

PanelWindow {
    id: root

    required property var targetScreen
    required property var applicationCatalog
    required property var pinnedApplications
    property var bar: null
    property var barWidgetRegistry: null
    property var capabilities: null
    property bool open: false
    property bool focusPrimed: false
    property bool focusAcquired: false
    property bool dismissImmediately: false
    readonly property bool windowActive: contentItem.Window.active
    property bool hoverReady: false
    property real uiScale: 1
    property real barHeight: 44
    property real reveal: open ? 1 : 0
    property var results: []
    property var openingPinnedIds: []
    property int lastSearchMs: 0
    readonly property int placeCount: placesModel.places.length
    readonly property int pinnedPlaceCount: placesModel.pinnedPlaces.length
    readonly property real outerInset: px(menuWidth < px(500) ? 10 : 14)
    readonly property real paneGap: px(menuWidth < px(500) ? 12 : 24)
    readonly property real rightColumnWidth: Math.max(0, Math.round((menuWidth - 2 * outerInset - paneGap) * 0.32))
    readonly property real tileHeight: px(98)
    readonly property real placeRowHeight: px(34)
    readonly property real placeGroupGap: px(12)
    readonly property real footerHeight: px(36)
    readonly property real rowRadius: Math.min(px(4), Commons.Style.cornerRadius)
    readonly property real trayIconSize: px(20) * 0.67
    readonly property int indicatorSlotCount: indicatorHost.count
    readonly property var indicatorSettings: {
        const configured = bar && typeof bar.barWidgetSettings === "function" ? bar.barWidgetSettings("omarchy.indicators") : {
            "id": "omarchy.indicators"
        };
        const settings = ({});
        for (const key in configured)
            settings[key] = configured[key];
        settings.alwaysShow = true;
        return settings;
    }
    readonly property real menuWidth: Math.min(px(568), screen ? screen.width - px(24) : px(568))
    // Leave room for four complete rows at the default size.
    readonly property real preferredMenuHeight: 2 * outerInset + header.height + panes.anchors.topMargin + 4 * tileHeight + panes.anchors.bottomMargin + footerHeight
    readonly property real menuHeight: Math.min(preferredMenuHeight, screen ? screen.height - barHeight - px(24) : preferredMenuHeight)

    PluginTranslations {
        id: strings
        directory: Qt.resolvedUrl("../../i18n")
    }

    function px(value) {
        return value * uiScale;
    }

    function indicatorHintFor(index) {
        return indicatorHost.hintFor(index);
    }

    function indicatorState() {
        return indicatorHost.snapshot();
    }

    function rebuild() {
        const started = Date.now();
        results = StartLogic.pinnedFirst(applicationCatalog.search(search.text), openingPinnedIds);
        lastSearchMs = Date.now() - started;
        appGrid.currentIndex = results.length ? 0 : -1;
        if (results.length)
            Qt.callLater(function () {
                appGrid.positionViewAtIndex(0, GridView.Contain);
            });
    }

    function moveSelection(horizontal, vertical) {
        appGrid.currentIndex = StartLogic.gridIndex(appGrid.currentIndex, horizontal, vertical, appGrid.columns, results.length);
        if (appGrid.currentIndex >= 0)
            appGrid.positionViewAtIndex(appGrid.currentIndex, GridView.Contain);
    }

    function launch(entry, floating) {
        if (entry && applicationCatalog.launch(entry.id, floating === true))
            close();
    }

    function launchFromPointer(entry, modifiers) {
        if (entry && applicationCatalog.launchFromPointer(entry.id, modifiers))
            close();
    }

    function launchSelection(floating) {
        if (appGrid.currentIndex >= 0 && appGrid.currentIndex < results.length)
            launch(results[appGrid.currentIndex], floating === true);
    }

    function togglePin(entry) {
        if (entry)
            pinnedApplications.toggle(entry.id);
    }

    function movePlaceSelection(offset) {
        const places = placesModel.places;
        if (!places.length) {
            placeList.currentIndex = -1;
            return;
        }
        let index = placeList.currentIndex;
        if (index < 0)
            index = offset > 0 ? -1 : places.length;
        let next = index + offset;
        while (next >= 0 && next < places.length && places[next].divider === true)
            next += offset;
        if (next < 0 || next >= places.length)
            return;
        placeList.currentIndex = next;
        placeList.positionViewAtIndex(next, ListView.Contain);
    }

    function openPlace(uri, modifiers, fromPointer) {
        if (applicationCatalog.launchPlace(uri, modifiers, fromPointer))
            close();
    }

    function openPowerControls() {
        close();
        if (bar && typeof bar.openPowerControls === "function")
            bar.openPowerControls();
    }

    function openOmarchyMenu() {
        close();
        if (bar && typeof bar.openOmarchyMenu === "function")
            bar.openOmarchyMenu("root");
    }

    function show() {
        if (open)
            return;
        if (bar)
            bar.requestPopout(root);
        hoverReady = false;
        openingPinnedIds = pinnedApplications.pins.slice(0);
        // Clear while closed so reopening after a search only rebuilds once.
        search.text = "";
        rebuild();
        dismissImmediately = false;
        open = true;
        Qt.callLater(function () {
            search.forceActiveFocus();
        });
    }

    function close(immediate) {
        if (!open && reveal <= 0)
            return;
        hoverReady = false;
        startHint.clear();
        dismissImmediately = immediate === true;
        open = false;
        if (bar)
            bar.releasePopout(root);
    }

    function toggle() {
        if (open)
            close();
        else
            show();
    }

    function beginFocusPrime() {
        if (open && backingWindowVisible)
            focusPrimeTimer.restart();
    }

    screen: targetScreen
    visible: open || reveal > 0.01
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        right: true
        bottom: true
        left: true
    }

    WlrLayershell.namespace: "tilelane-start-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    // Acquire keyboard focus on open/reopen, then release the compositor-wide
    // pointer grab so outside clicks can reach the other monitors.
    WlrLayershell.keyboardFocus: open ? (focusPrimed ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive) : WlrKeyboardFocus.None

    mask: Region {
        width: root.open ? root.width : 0
        height: root.open ? root.height : 0
    }

    onOpenChanged: {
        focusPrimed = false;
        focusAcquired = open && windowActive;
        if (open) {
            applicationCatalog.refreshIcons();
            beginFocusPrime();
        } else
            focusPrimeTimer.stop();
    }

    // Observe the whole window: moving focus between controls is not a handoff.
    // Wait until this opening acquires focus before reacting to its loss.
    onWindowActiveChanged: {
        if (!open)
            return;
        if (windowActive)
            focusAcquired = true;
        else if (focusAcquired)
            Qt.callLater(function () {
                if (root.open && root.focusAcquired && !root.windowActive)
                    root.close(true);
            });
    }

    onBackingWindowVisibleChanged: {
        beginFocusPrime();
        if (!backingWindowVisible || !open) {
            hoverReady = false;
            return;
        }
        Qt.callLater(function () {
            if (root.open && root.backingWindowVisible)
                root.hoverReady = true;
        });
    }

    Timer {
        id: focusPrimeTimer
        interval: 75
        onTriggered: if (root.open)
            root.focusPrimed = true
    }

    Variants {
        model: root.open ? Quickshell.screens : []

        delegate: Component {
            PanelWindow {
                required property var modelData

                screen: modelData
                visible: root.open && !!root.screen && modelData.name !== root.screen.name
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.namespace: "tilelane-start-dismiss"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                anchors {
                    top: true
                    right: true
                    bottom: true
                    left: true
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    onPressed: root.close()
                }
            }
        }
    }

    Behavior on reveal {
        enabled: !root.dismissImmediately
        NumberAnimation {
            duration: root.bar && typeof root.bar.motionDuration === "function" ? root.bar.motionDuration(root.open ? 110 : 80) : 0
            easing.type: Easing.OutCubic
        }
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            // Hyprland can retain layer focus when an application maps behind
            // Start. Release it so the new window can receive input as well.
            if (root.open && event.name === "openwindow")
                root.close(true);
        }
    }

    Connections {
        target: root.applicationCatalog

        function onIndexRevisionChanged() {
            if (root.open)
                root.rebuild();
        }
    }

    PlacesModel {
        id: placesModel

        fileManager: root.capabilities ? root.capabilities.fileManager : ""
    }

    Shortcut {
        enabled: root.open
        sequences: [StandardKey.Cancel]
        context: Qt.ApplicationShortcut
        onActivated: root.close()
    }

    Rectangle {
        anchors.fill: parent
        color: Commons.Color.menu.scrim
        opacity: root.reveal

        MouseArea {
            anchors.fill: parent
            enabled: root.open
            acceptedButtons: Qt.AllButtons
            onPressed: root.close()
        }
    }

    Rectangle {
        id: menuCard

        enabled: root.open
        width: root.menuWidth
        height: root.menuHeight
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.px(5)
        anchors.bottomMargin: root.barHeight + root.px(7)
        radius: Commons.Style.cornerRadius
        color: Commons.Color.menu.background
        border.color: Commons.Color.menu.border
        border.width: Math.max(1, Math.round(root.px(1)))
        opacity: root.reveal

        MouseArea {
            anchors.fill: parent
            onClicked: function (event) {
                event.accepted = true;
            }
        }

        // During the brief Exclusive phase, a click from another monitor can
        // arrive with translated coordinates. Dismiss rather than launch an
        // app, while leaving keyboard search available immediately.
        MouseArea {
            z: 1
            anchors.fill: parent
            enabled: root.open && !root.focusPrimed
            acceptedButtons: Qt.AllButtons
            onPressed: root.close()
        }

        Item {
            anchors.fill: parent
            anchors.margins: root.outerInset

            Item {
                id: header
                width: parent.width
                height: root.px(40)

                TextField {
                    id: search

                    // Search filters applications only. Keep its edges tied to that list.
                    width: appGrid.width
                    height: parent.height
                    leftPadding: root.px(38)
                    rightPadding: clearSearch.visible ? clearSearch.width + root.px(10) + (matchCount.visible ? matchCount.width + root.px(8) : 0) : root.px(10)
                    placeholderText: strings.t("start.search")
                    color: Commons.Color.menu.text
                    placeholderTextColor: Commons.Util.alpha(Commons.Color.menu.text, 0.78)
                    selectionColor: Commons.Style.selectionFill
                    selectedTextColor: Commons.Color.menu.text
                    font.family: Commons.Style.font.menuFamily
                    font.pixelSize: Commons.Style.font.title
                    selectByMouse: true
                    activeFocusOnTab: true
                    Accessible.name: strings.t("start.search")
                    Accessible.description: "Type to search, use the arrow keys to select, Enter to launch, and Ctrl+Space to pin or unpin"

                    background: Item {
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Commons.Style.spacing.hairline
                            color: search.activeFocus ? Commons.Util.alpha(Commons.Color.accent, 0.5) : Commons.Util.alpha(Commons.Color.menu.text, 0.16)
                        }
                    }

                    OpticalStatusGlyph {
                        anchors.left: parent.left
                        anchors.leftMargin: root.px(12)
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰍉"
                        color: search.activeFocus ? Commons.Color.accent : Commons.Color.menu.text
                        fontFamily: Commons.Style.font.family
                        uiScale: root.uiScale
                        opticalSize: root.px(16)
                        opticalPaintedSize: root.px(15)
                    }

                    Text {
                        id: matchCount

                        anchors.right: clearSearch.left
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text.trim().length > 0 && implicitWidth + root.px(186) <= search.width
                        text: root.results.length === 1 ? strings.t("start.oneResult") : strings.t("start.results").arg(root.results.length)
                        textFormat: Text.PlainText
                        color: Commons.Util.alpha(Commons.Color.menu.text, 0.74)
                        font.family: Commons.Style.font.menuFamily
                        font.pixelSize: Commons.Style.font.bodySmall
                    }

                    ToolButton {
                        id: clearSearch

                        anchors.right: parent.right
                        anchors.rightMargin: root.px(4)
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.px(32)
                        height: width
                        visible: search.text.length > 0
                        focusPolicy: Qt.NoFocus
                        Accessible.name: strings.t("start.clear")
                        onClicked: {
                            search.clear();
                            search.forceActiveFocus();
                        }
                        contentItem: Text {
                            text: "×"
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            color: Commons.Color.menu.text
                            font.family: Commons.Style.font.family
                            font.pixelSize: Commons.Style.font.heading
                        }
                        background: Rectangle {
                            radius: root.rowRadius
                            color: clearSearch.hovered || clearSearch.down ? Commons.Color.menu.selectedBackground : "transparent"
                        }
                    }

                    onTextChanged: if (root.open)
                        root.rebuild()
                    Keys.onPressed: function (event) {
                        if (event.key === Qt.Key_Up)
                            root.moveSelection(0, -1);
                        else if (event.key === Qt.Key_Down)
                            root.moveSelection(0, 1);
                        else if ((event.key === Qt.Key_Left || event.key === Qt.Key_Right) && event.modifiers === Qt.NoModifier && !search.selectedText && search.cursorPosition === search.length)
                            root.moveSelection(event.key === Qt.Key_Left ? -1 : 1, 0);
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                            root.launchSelection((event.modifiers & Qt.ControlModifier) !== 0);
                        else if (event.key === Qt.Key_Space && event.modifiers === Qt.ControlModifier) {
                            if (appGrid.currentIndex >= 0 && appGrid.currentIndex < root.results.length)
                                root.togglePin(root.results[appGrid.currentIndex]);
                        } else
                            return;
                        event.accepted = true;
                    }
                }

                Text {
                    anchors.right: parent.right
                    width: root.rightColumnWidth
                    height: parent.height
                    leftPadding: root.px(12)
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    text: strings.t("start.places")
                    textFormat: Text.PlainText
                    color: Commons.Color.menu.text
                    font.family: Commons.Style.font.menuFamily
                    font.pixelSize: Commons.Style.font.subtitle
                    font.weight: Font.DemiBold
                }
            }

            Row {
                id: panes
                anchors.top: header.bottom
                anchors.topMargin: root.px(12)
                anchors.bottom: footer.top
                anchors.bottomMargin: root.px(14)
                width: parent.width
                spacing: root.paneGap

                GridView {
                    id: appGrid

                    readonly property int columns: Math.max(1, Math.min(3, Math.floor(width / root.px(96))))
                    readonly property int rows: Math.max(1, Math.min(4, Math.floor(height / root.px(82))))
                    readonly property bool compact: cellHeight < root.px(94)
                    cellWidth: Math.max(1, Math.floor(width / columns))
                    cellHeight: Math.max(root.px(82), height / rows)
                    snapMode: GridView.SnapToRow

                    width: Math.max(0, parent.width - root.rightColumnWidth - parent.spacing)
                    height: Math.max(0, parent.height)
                    activeFocusOnTab: false
                    clip: true
                    model: root.results
                    boundsBehavior: Flickable.StopAtBounds
                    keyNavigationEnabled: false
                    keyNavigationWraps: false

                    Accessible.name: "Applications"
                    Accessible.description: "Use the search box to select and launch applications"

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        focusPolicy: Qt.NoFocus
                    }

                    delegate: Item {
                        id: appTile

                        required property var modelData
                        required property int index
                        readonly property bool selected: appGrid.currentIndex === index && search.activeFocus
                        readonly property bool pinned: root.pinnedApplications.isPinned(modelData.id)

                        width: appGrid.cellWidth
                        height: appGrid.cellHeight

                        Accessible.role: Accessible.Button
                        Accessible.selected: selected
                        Accessible.name: "Launch " + String(modelData.name || modelData.id || "application")
                        Accessible.description: pinned ? "Application; pinned" : "Application"
                        Accessible.onPressAction: root.launch(modelData)

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: root.px(3)
                            radius: root.rowRadius
                            color: appTile.selected || tileHover.hovered ? Commons.Color.menu.selectedBackground : "transparent"
                        }

                        HoverHandler {
                            id: tileHover

                            enabled: root.open && root.hoverReady
                        }

                        Image {
                            id: appIcon

                            anchors.horizontalCenter: parent.horizontalCenter
                            y: root.px(appGrid.compact ? 8 : 13)
                            width: root.px(appGrid.compact ? 28 : 36)
                            height: width
                            source: root.applicationCatalog.iconSource(appTile.modelData.icon)
                            sourceSize.width: width * Screen.devicePixelRatio
                            sourceSize.height: height * Screen.devicePixelRatio
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }

                        Text {
                            anchors.centerIn: appIcon
                            visible: appIcon.status === Image.Null || appIcon.status === Image.Error
                            text: String(appTile.modelData.name || "?").slice(0, 1).toUpperCase()
                            textFormat: Text.PlainText
                            color: Commons.Color.menu.text
                            font.family: Commons.Style.font.menuFamily
                            font.pixelSize: Commons.Style.font.display
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: appIcon.bottom
                            anchors.topMargin: root.px(appGrid.compact ? 4 : 8)
                            width: Math.max(0, parent.width - root.px(8))
                            height: Math.max(0, parent.height - y - root.px(4))
                            horizontalAlignment: Text.AlignHCenter
                            text: appTile.modelData.name
                            textFormat: Text.PlainText
                            color: appTile.selected ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                            font.weight: appTile.selected ? Font.DemiBold : Font.Normal
                            font.family: Commons.Style.font.menuFamily
                            font.pixelSize: Commons.Style.font.bodySmall
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: appPointer

                            property bool controlOnPress: false

                            anchors.fill: parent
                            hoverEnabled: root.open && root.hoverReady
                            cursorShape: Qt.PointingHandCursor
                            onEntered: {
                                appGrid.currentIndex = appTile.index;
                            }
                            onPressed: function (event) {
                                controlOnPress = event.button === Qt.LeftButton && (event.modifiers & Qt.ControlModifier) !== 0;
                            }
                            onCanceled: controlOnPress = false
                            onClicked: function (event) {
                                const modifiers = controlOnPress || (event.modifiers & Qt.ControlModifier) !== 0 ? Qt.ControlModifier : Qt.NoModifier;
                                controlOnPress = false;
                                root.launchFromPointer(appTile.modelData, modifiers);
                            }
                        }

                        ToolButton {
                            id: pinButton

                            readonly property string actionName: appTile.pinned ? "Unpin " + appTile.modelData.name + " from Start" : "Pin " + appTile.modelData.name + " to Start"
                            readonly property bool tooltipHovered: hovered && opacity > 0
                            readonly property string hintText: HintLogic.withShortcut(appTile.pinned ? "Unpin from Start" : "Pin to Start", HintLogic.displayShortcut("Ctrl+Space"))

                            z: 2
                            x: Math.min(parent.width - width - root.px(3), appIcon.x + appIcon.width + root.px(1))
                            y: Math.max(root.px(3), appIcon.y - root.px(4))
                            width: root.px(24)
                            height: width
                            focusPolicy: Qt.NoFocus
                            hoverEnabled: root.open && root.hoverReady
                            opacity: appTile.pinned || tileHover.hovered || hovered || activeFocus ? 1 : 0

                            Accessible.name: actionName
                            Accessible.description: "Change Start menu pins"
                            Keys.onReturnPressed: clicked()
                            Keys.onEnterPressed: clicked()
                            onClicked: {
                                search.forceActiveFocus();
                                appGrid.currentIndex = appTile.index;
                                root.togglePin(appTile.modelData);
                            }
                            onTooltipHoveredChanged: {
                                if (tooltipHovered)
                                    startHint.showFor(pinButton, hintText, 550);
                                else
                                    startHint.hideFor(pinButton);
                            }

                            contentItem: Text {
                                text: appTile.pinned ? "\uDB81\uDC03" : "\uDB82\uDD31"
                                textFormat: Text.PlainText
                                color: appTile.pinned ? Commons.Color.accent : pinButton.hovered || pinButton.activeFocus ? Commons.Color.menu.text : Commons.Util.alpha(Commons.Color.menu.text, 0.66)
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.family: Commons.Style.font.family
                                font.pixelSize: root.px(12)
                                opacity: pinButton.hovered ? 1 : 0.8
                            }

                            background: Rectangle {
                                radius: root.rowRadius
                                color: pinButton.down ? Commons.Style.pressedFillFor(Commons.Color.menu.text, Commons.Color.accent, Commons.Color.urgent) : pinButton.hovered || pinButton.activeFocus ? Commons.Color.menu.selectedBackground : "transparent"
                                border.color: Commons.Color.accent
                                border.width: pinButton.activeFocus ? Math.max(1, Math.round(root.px(1))) : 0
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width
                        wrapMode: Text.Wrap
                        visible: root.results.length === 0
                        text: "No applications found"
                        textFormat: Text.PlainText
                        color: Commons.Util.alpha(Commons.Color.menu.text, 0.8)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.family: Commons.Style.font.menuFamily
                        font.pixelSize: Commons.Style.font.body
                    }
                }

                ListView {
                    id: placeList

                    width: root.rightColumnWidth
                    height: Math.max(0, parent.height)
                    clip: true
                    model: placesModel.places
                    boundsBehavior: Flickable.StopAtBounds
                    activeFocusOnTab: true

                    Accessible.name: "Places"
                    Accessible.description: "Folders and locations from Files; Ctrl+Click or Ctrl+Enter opens a floating window"

                    onActiveFocusChanged: {
                        if (activeFocus && (currentIndex < 0 || currentIndex >= placesModel.places.length || placesModel.places[currentIndex].divider === true)) {
                            currentIndex = 0;
                            positionViewAtIndex(0, ListView.Contain);
                        }
                    }

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        focusPolicy: Qt.NoFocus
                    }

                    delegate: Rectangle {
                        id: placeRow

                        required property var modelData
                        required property int index

                        width: ListView.view.width
                        height: modelData.divider === true ? root.placeGroupGap : root.placeRowHeight
                        radius: root.rowRadius
                        color: modelData.divider !== true && (placeMouse.containsMouse || placeList.activeFocus && placeList.currentIndex === index) ? Commons.Color.menu.selectedBackground : "transparent"
                        border.color: placeList.activeFocus && placeList.currentIndex === index ? Commons.Color.accent : Commons.Color.menu.selectedBorder
                        border.width: modelData.divider !== true && placeList.activeFocus && placeList.currentIndex === index ? Math.max(1, Math.round(root.px(1))) : 0

                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.divider === true ? "" : "Open " + String(modelData.name || "place") + " in Files"
                        Accessible.ignored: modelData.divider === true
                        Accessible.onPressAction: root.openPlace(modelData.uri)

                        Row {
                            visible: placeRow.modelData.divider !== true
                            anchors.fill: parent
                            anchors.leftMargin: root.px(12)
                            anchors.rightMargin: root.px(10)
                            spacing: root.px(10)

                            ToolButton {
                                id: placeIcon

                                width: root.px(18)
                                height: width
                                anchors.verticalCenter: parent.verticalCenter
                                padding: 0
                                focusPolicy: Qt.NoFocus
                                icon.name: String(placeRow.modelData.iconName || "folder-symbolic")
                                icon.width: root.px(16)
                                icon.height: root.px(16)
                                icon.color: Commons.Color.menu.text
                                background: null
                            }

                            Text {
                                width: Math.max(0, parent.width - placeIcon.width - parent.spacing)
                                anchors.verticalCenter: parent.verticalCenter
                                text: String(placeRow.modelData.name || "")
                                textFormat: Text.PlainText
                                color: Commons.Color.menu.text
                                font.family: Commons.Style.font.menuFamily
                                font.pixelSize: Commons.Style.font.subtitle
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: placeMouse

                            property bool controlOnPress: false

                            anchors.fill: parent
                            enabled: placeRow.modelData.divider !== true
                            hoverEnabled: root.open && root.hoverReady && enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onEntered: placeList.currentIndex = placeRow.index
                            onPressed: function (event) {
                                controlOnPress = (event.modifiers & Qt.ControlModifier) !== 0;
                            }
                            onCanceled: controlOnPress = false
                            onClicked: function (event) {
                                const modifiers = controlOnPress || (event.modifiers & Qt.ControlModifier) !== 0 ? Qt.ControlModifier : Qt.NoModifier;
                                controlOnPress = false;
                                placeList.forceActiveFocus();
                                root.openPlace(placeRow.modelData.uri, modifiers, true);
                            }
                        }
                    }

                    Keys.onUpPressed: root.movePlaceSelection(-1)
                    Keys.onDownPressed: root.movePlaceSelection(1)
                    Keys.onReturnPressed: function (event) {
                        if (currentIndex >= 0 && currentIndex < placesModel.places.length)
                            root.openPlace(placesModel.places[currentIndex].uri, event.modifiers, false);
                    }
                    Keys.onEnterPressed: function (event) {
                        if (currentIndex >= 0 && currentIndex < placesModel.places.length)
                            root.openPlace(placesModel.places[currentIndex].uri, event.modifiers, false);
                    }
                }
            }

            Item {
                id: footer
                anchors.bottom: parent.bottom
                width: parent.width
                height: root.footerHeight

                Rectangle {
                    id: omarchyMenuButton

                    readonly property real horizontalPadding: root.px(12)
                    readonly property real iconGap: root.px(10)
                    readonly property real chromeWidth: horizontalPadding * 2 + omarchyMenuIcon.width + iconGap

                    width: Math.min(Math.ceil(omarchyMenuLabel.implicitWidth + chromeWidth), parent.width * 0.44)
                    height: parent.height
                    activeFocusOnTab: true
                    readonly property bool tooltipHovered: omarchyMenuPointer.containsMouse
                    readonly property string hintText: root.bar ? root.bar.shortcut("Omarchy menu") : ""
                    radius: root.rowRadius
                    border.color: Commons.Color.accent
                    border.width: activeFocus ? Math.max(1, Math.round(root.px(1))) : 0
                    color: omarchyMenuPointer.pressed ? Commons.Style.pressedFillFor(Commons.Color.menu.text, Commons.Color.accent, Commons.Color.urgent) : omarchyMenuPointer.containsMouse || activeFocus ? Commons.Color.menu.selectedBackground : "transparent"

                    Accessible.role: Accessible.Button
                    Accessible.name: "Open Omarchy menu"
                    Accessible.description: HintLogic.withShortcut("Open the native Omarchy actions and settings menu", hintText)
                    Accessible.onPressAction: root.openOmarchyMenu()
                    Keys.onSpacePressed: root.openOmarchyMenu()
                    Keys.onReturnPressed: root.openOmarchyMenu()
                    Keys.onEnterPressed: root.openOmarchyMenu()

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: omarchyMenuButton.horizontalPadding
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: omarchyMenuButton.iconGap

                        OpticalStatusGlyph {
                            id: omarchyMenuIcon

                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰒓"
                            color: Commons.Color.menu.text
                            fontFamily: Commons.Style.font.family
                            uiScale: root.uiScale
                            opticalSize: root.px(16)
                            opticalPaintedSize: root.px(15)
                        }

                        Text {
                            id: omarchyMenuLabel

                            anchors.verticalCenter: parent.verticalCenter
                            text: "Omarchy menu"
                            width: Math.max(0, Math.min(implicitWidth, omarchyMenuButton.width - omarchyMenuButton.chromeWidth))
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            color: Commons.Color.menu.text
                            font.family: Commons.Style.font.menuFamily
                            font.pixelSize: Commons.Style.font.subtitle
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: omarchyMenuPointer

                        anchors.fill: parent
                        hoverEnabled: root.open && root.hoverReady
                        cursorShape: Qt.PointingHandCursor
                        onEntered: startHint.showFor(omarchyMenuButton, omarchyMenuButton.hintText, 550)
                        onExited: startHint.hideFor(omarchyMenuButton)
                        onClicked: root.openOmarchyMenu()
                    }
                }

                Flickable {
                    id: indicatorStrip

                    readonly property real availableWidth: Math.max(0, footer.width - omarchyMenuButton.width - powerButton.width - root.px(32))

                    x: Math.round(omarchyMenuButton.width + root.px(16) + Math.max(0, (availableWidth - width) / 2))
                    width: Math.min(contentWidth, availableWidth)
                    contentWidth: indicatorHost.implicitWidth
                    contentHeight: height
                    interactive: contentWidth > width
                    boundsBehavior: Flickable.StopAtBounds
                    height: root.px(32)
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    StartIndicators {
                        id: indicatorHost

                        width: implicitWidth
                        height: implicitHeight
                        anchors.centerIn: parent
                        registry: root.barWidgetRegistry
                        bar: root.bar
                        settings: root.indicatorSettings
                        targetGlyphSize: root.trayIconSize
                    }

                    Row {
                        anchors.fill: parent
                        visible: root.indicatorSlotCount > 0

                        Repeater {
                            id: indicatorHoverFrames

                            model: root.indicatorSlotCount

                            Item {
                                id: indicatorFrame

                                required property int index
                                readonly property var slot: indicatorHost.slotAt(index)
                                readonly property string hintText: root.indicatorHintFor(index)
                                readonly property bool tooltipHovered: indicatorHover.hovered

                                width: slot ? slot.width : 0
                                height: indicatorStrip.height

                                // Paint behind the native glyphs while keeping hover
                                // detection above their hover-enabled MouseAreas.
                                Rectangle {
                                    parent: indicatorStrip.contentItem
                                    z: -1
                                    x: indicatorFrame.x
                                    y: indicatorFrame.y
                                    width: indicatorFrame.width
                                    height: indicatorFrame.height
                                    radius: root.rowRadius
                                    color: indicatorHover.hovered ? Commons.Color.menu.selectedBackground : "transparent"
                                }

                                HoverHandler {
                                    id: indicatorHover

                                    enabled: root.open && root.hoverReady
                                    blocking: false
                                    onHoveredChanged: {
                                        if (hovered) {
                                            Qt.callLater(function () {
                                                if (indicatorHover.hovered)
                                                    startHint.showFor(indicatorFrame, indicatorFrame.hintText, 500);
                                            });
                                        } else {
                                            startHint.hideFor(indicatorFrame);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: powerButton

                    readonly property real horizontalPadding: root.px(12)
                    readonly property real iconGap: root.px(10)
                    readonly property real chromeWidth: horizontalPadding * 2 + powerIcon.width + iconGap

                    anchors.right: parent.right
                    width: Math.min(Math.ceil(systemLabel.implicitWidth + chromeWidth), parent.width * 0.32)
                    height: root.footerHeight
                    activeFocusOnTab: true
                    readonly property bool tooltipHovered: powerMouse.containsMouse
                    readonly property string hintText: root.bar ? root.bar.shortcut("System menu") : ""
                    radius: root.rowRadius
                    color: powerMouse.pressed ? Commons.Style.pressedFillFor(Commons.Color.menu.text, Commons.Color.accent, Commons.Color.urgent) : powerMouse.containsMouse || activeFocus ? Commons.Color.menu.selectedBackground : "transparent"
                    border.color: activeFocus ? Commons.Color.accent : Commons.Color.menu.selectedBorder
                    border.width: activeFocus ? Math.max(1, Math.round(root.px(1))) : 0

                    Accessible.role: Accessible.Button
                    Accessible.name: "System"
                    Accessible.description: HintLogic.withShortcut("Open Omarchy system controls", hintText)
                    Accessible.onPressAction: root.openPowerControls()
                    Keys.onSpacePressed: root.openPowerControls()
                    Keys.onReturnPressed: root.openPowerControls()
                    Keys.onEnterPressed: root.openPowerControls()

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: powerButton.horizontalPadding
                        spacing: powerButton.iconGap

                        OpticalStatusGlyph {
                            id: powerIcon

                            anchors.verticalCenter: parent.verticalCenter
                            text: "⏻"
                            color: Commons.Color.menu.text
                            fontFamily: Commons.Style.font.family
                            uiScale: root.uiScale
                            opticalSize: root.px(16)
                            opticalPaintedSize: root.px(15)
                        }

                        Text {
                            id: systemLabel

                            anchors.verticalCenter: parent.verticalCenter
                            text: "System"
                            width: Math.max(0, Math.min(implicitWidth, powerButton.width - powerButton.chromeWidth))
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            color: Commons.Color.menu.text
                            font.family: Commons.Style.font.menuFamily
                            font.pixelSize: Commons.Style.font.subtitle
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: powerMouse

                        anchors.fill: parent
                        hoverEnabled: root.open && root.hoverReady
                        cursorShape: Qt.PointingHandCursor
                        onEntered: startHint.showFor(powerButton, powerButton.hintText, 550)
                        onExited: startHint.hideFor(powerButton)
                        onClicked: {
                            powerButton.forceActiveFocus();
                            root.openPowerControls();
                        }
                    }
                }
            }
        }
    }

    BarHint {
        id: startHint

        barWindow: root
        uiScale: root.uiScale
    }
}
