import QtQuick
import QtQuick.Window
import Quickshell.Io
import "../TrayIconSource.js" as TrayIconSource

Item {
    id: root

    required property string source
    property string trayItemId: ""
    property string trayItemLabel: ""
    property string trayItemTitle: ""
    property var applicationCatalog: null
    required property real iconSize
    required property color foreground
    readonly property var resolvedIcon: {
        const catalog = root.applicationCatalog;
        if (!catalog)
            return TrayIconSource.resolveIcon(source, trayItemId, trayItemLabel, trayItemTitle, null);
        // Track catalog updates so tray icons refresh after initial scan,
        // package installs, and live Omarchy icon-theme changes.
        catalog.revision;
        catalog.indexRevision;
        catalog.iconThemeRevision;
        catalog.iconIndex;
        return TrayIconSource.resolveIcon(source, trayItemId, trayItemLabel, trayItemTitle, {
            entries: catalog.entries || [],
            trustedUrl: function (name) {
                return typeof catalog.trustedIconUrl === "function" ? catalog.trustedIconUrl(name) : "";
            },
            hasThemeIcon: function (name) {
                return typeof catalog.hasThemeIcon === "function" ? catalog.hasThemeIcon(name) : true;
            }
        });
    }
    readonly property string safeSource: resolvedIcon.source
    readonly property string resolvedIconName: resolvedIcon.iconName
    readonly property bool symbolic: resolvedIcon.symbolic
    readonly property bool roamPixmap: /^Roam_status_icon_[0-9]{1,6}$/.test(trayItemId) && /^image:\/\/(?:qspixmap|qsimage)\//.test(source)
    readonly property string badgeProbePath: decodeURIComponent(String(Qt.resolvedUrl("../../scripts/roam-tray-badge")).replace(/^file:\/\//, ""))
    property bool roamUnread: false
    property bool badgeReady: false
    property int badgeGeneration: 0
    property int runningBadgeGeneration: 0
    property real opticalScale: 1
    property real opticalCenterX: 0.5
    property real opticalCenterY: 0.5
    property string measuredSource: ""
    property int measureGeneration: 0
    property bool measurePending: false

    readonly property real devicePixelRatio: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1

    function resetOpticalBounds() {
        measureGeneration++;
        measuredSource = "";
        opticalScale = 1;
        opticalCenterX = 0.5;
        opticalCenterY = 0.5;
        measurePending = false;
        measureTimer.stop();
        opticalProbe.cancel();
    }

    function scheduleOpticalMeasure() {
        if (!badgeReady || root.safeSource === "" || root.measuredSource === root.safeSource)
            return;
        if (trayImage.status !== Image.Ready || root.iconSize <= 0 || !root.visible || !root.Window.window || !root.Window.window.visible) {
            measurePending = true;
            return;
        }
        measurePending = false;
        measureTimer.restart();
    }

    function runOpticalMeasure() {
        if (!badgeReady || root.safeSource === "" || root.measuredSource === root.safeSource)
            return;
        if (trayImage.status !== Image.Ready || root.iconSize <= 0 || !root.visible || !root.Window.window || !root.Window.window.visible) {
            measurePending = true;
            return;
        }
        const generation = ++measureGeneration;
        const targetSource = root.safeSource;
        const started = trayImage.grabToImage(function (result) {
            if (generation !== root.measureGeneration || targetSource !== root.safeSource || !result)
                return;
            opticalProbe.measure(generation, targetSource, result);
        }, Qt.size(32, 32));
        if (!started)
            measurePending = true;
    }

    function refreshBadge() {
        badgeGeneration++;
        if (!roamPixmap) {
            roamUnread = false;
            return;
        }
        runBadgeProbe();
    }

    function runBadgeProbe() {
        if (!roamPixmap || badgeProbe.running)
            return;
        runningBadgeGeneration = badgeGeneration;
        badgeProbe.command = [badgeProbePath, trayItemId];
        badgeProbe.running = true;
    }

    onSourceChanged: if (badgeReady)
        Qt.callLater(root.refreshBadge)
    onTrayItemIdChanged: if (badgeReady)
        Qt.callLater(root.refreshBadge)
    onSafeSourceChanged: {
        resetOpticalBounds();
        if (badgeReady)
            Qt.callLater(root.scheduleOpticalMeasure);
    }
    onDevicePixelRatioChanged: {
        resetOpticalBounds();
        if (badgeReady)
            Qt.callLater(root.scheduleOpticalMeasure);
    }
    onVisibleChanged: if (visible && measurePending)
        Qt.callLater(root.scheduleOpticalMeasure)
    Component.onCompleted: {
        badgeReady = true;
        refreshBadge();
        Qt.callLater(root.scheduleOpticalMeasure);
    }

    implicitWidth: iconSize
    implicitHeight: iconSize

    Timer {
        id: measureTimer

        interval: 32
        onTriggered: root.runOpticalMeasure()
    }

    Connections {
        target: root.Window.window

        function onVisibleChanged() {
            if (root.measurePending)
                Qt.callLater(root.scheduleOpticalMeasure);
        }
    }

    Image {
        id: trayImage
        objectName: "trayImage"

        readonly property real displaySize: root.iconSize * root.opticalScale

        x: root.iconSize / 2 - root.opticalCenterX * displaySize
        y: root.iconSize / 2 - root.opticalCenterY * displaySize
        width: displaySize
        height: displaySize
        fillMode: Image.PreserveAspectFit
        sourceSize.width: Math.max(1, Math.round(displaySize * Screen.devicePixelRatio))
        sourceSize.height: Math.max(1, Math.round(displaySize * Screen.devicePixelRatio))
        source: root.safeSource
        onStatusChanged: if (status === Image.Ready)
            Qt.callLater(root.scheduleOpticalMeasure)
        layer.enabled: root.symbolic
        layer.effect: ShaderEffect {
            property var source
            property color foreground: root.foreground

            fragmentShader: Qt.resolvedUrl("../shaders/tray-symbolic.frag.qsb")
        }
    }

    Canvas {
        id: opticalProbe

        width: 32
        height: 32
        canvasSize: Qt.size(32, 32)
        visible: false
        opacity: 0
        renderTarget: Canvas.Image
        renderStrategy: Canvas.Immediate
        property int activeGeneration: 0
        property string activeSource: ""
        property string activeUrl: ""
        property var activeGrab: null

        function cancel() {
            if (activeUrl !== "")
                unloadImage(activeUrl);
            activeGeneration = 0;
            activeSource = "";
            activeUrl = "";
            activeGrab = null;
            visible = false;
        }

        function measure(generation, targetSource, grabResult) {
            cancel();
            activeGeneration = generation;
            activeSource = targetSource;
            activeGrab = grabResult;
            activeUrl = String(grabResult.url || "");
            if (activeUrl === "") {
                cancel();
                return;
            }
            visible = true;
            loadImage(activeUrl);
            if (isImageLoaded(activeUrl))
                requestPaint();
        }

        onImageLoaded: if (activeUrl !== "" && isImageLoaded(activeUrl))
            requestPaint()

        onPaint: {
            if (activeUrl === "" || !isImageLoaded(activeUrl))
                return;
            const generation = activeGeneration;
            const targetSource = activeSource;
            const url = activeUrl;
            const ctx = getContext("2d");
            const pw = canvasSize.width;
            const ph = canvasSize.height;
            ctx.resetTransform();
            ctx.clearRect(0, 0, pw, ph);
            ctx.drawImage(url, 0, 0, pw, ph);
            const imgData = ctx.getImageData(0, 0, pw, ph);
            const bounds = TrayIconSource.opticalBoundsFromRgba(imgData.data, imgData.width, imgData.height);
            cancel();
            if (generation !== root.measureGeneration || targetSource !== root.safeSource)
                return;
            root.measuredSource = targetSource;
            root.opticalScale = bounds.scale;
            root.opticalCenterX = bounds.centerX;
            root.opticalCenterY = bounds.centerY;
        }
    }

    Rectangle {
        objectName: "roamUnreadBadge"
        visible: root.roamPixmap && root.roamUnread
        x: root.iconSize * 0.62
        y: root.iconSize * 0.10
        width: root.iconSize * 0.25
        height: width
        radius: width / 2
        color: "#ed5656"
    }

    Process {
        id: badgeProbe
        objectName: "roamBadgeProbe"

        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (root.runningBadgeGeneration !== root.badgeGeneration || !root.roamPixmap)
                    return;
                const value = text.trim();
                if (value === "1" || value === "0")
                    root.roamUnread = value === "1";
            }
        }
        onExited: {
            if (root.runningBadgeGeneration !== root.badgeGeneration)
                Qt.callLater(root.runBadgeProbe);
        }
    }
}
