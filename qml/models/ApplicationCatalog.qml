pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../AppIdentity.js" as AppIdentity
import "../StartLogic.js" as StartLogic

QtObject {
    id: root

    property string omarchyPath: Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string userIconsPath: (Quickshell.env("XDG_DATA_HOME") || homeDir + "/.local/share") + "/icons/"
    readonly property string iconRevisionPath: (Quickshell.env("XDG_STATE_HOME") || homeDir + "/.local/state") + "/omarchy/current/icons.revision"
    property var appLibrary: null
    property var identityOverrides: ({})
    property int revision: 0
    property int indexRevision: 0
    property int iconThemeRevision: 0
    property string lastIconLinksRevision: ""
    property bool iconRevisionInitialized: false
    readonly property var entries: DesktopEntries.applications.values || []
    property var applicationIndex: []
    property var configuredHiddenEntryIds: ({})
    property var desktopHiddenEntryIds: ({})
    property int iconRefreshesRemaining: 0
    property var iconIndex: ({})
    property bool iconRefreshPending: false
    readonly property string iconScannerPath: decodeURIComponent(String(Qt.resolvedUrl("../../scripts/application-icons")).replace(/^file:\/\//, ""))
    readonly property string hiddenScannerPath: decodeURIComponent(String(Qt.resolvedUrl("../../scripts/hidden-desktop-entries")).replace(/^file:\/\//, ""))
    readonly property string launchHelperPath: decodeURIComponent(String(Qt.resolvedUrl("../../scripts/launch-application")).replace(/^file:\/\//, ""))

    onIdentityOverridesChanged: revision++

    function entryForId(desktopId) {
        return DesktopEntries.byId(String(desktopId || "")) || AppIdentity.entryById(entries, desktopId);
    }

    function presentationForId(desktopId) {
        return AppIdentity.entryById(applicationIndex, desktopId);
    }

    function entryIsHidden(entry) {
        if (!entry)
            return true;
        const id = String(entry.id || "");
        const normalized = StartLogic.normalizedDesktopId(id);
        return entry.noDisplay === true || configuredHiddenEntryIds[id] === true || configuredHiddenEntryIds[normalized] === true || desktopHiddenEntryIds[id] === true;
    }

    function identityEntries() {
        const visible = [];
        for (let index = 0; index < entries.length; index++) {
            if (!entryIsHidden(entries[index]))
                visible.push(entries[index]);
        }
        return visible;
    }

    function entryFor(record) {
        const visibleEntries = identityEntries();
        const resolved = AppIdentity.findEntry(visibleEntries, record, identityOverrides);
        if (resolved)
            return resolved;
        const candidates = AppIdentity.identityCandidates(record);
        for (let index = 0; index < candidates.length; index++) {
            const heuristic = DesktopEntries.heuristicLookup(candidates[index]);
            if (heuristic && !entryIsHidden(heuristic))
                return heuristic;
        }
        return null;
    }

    function identityFor(record) {
        return AppIdentity.identity(entryFor(record), record);
    }

    function indexedIconUrl(path) {
        if (typeof path !== "string" || !path)
            return "";
        const url = "file://" + path.split("/").map(encodeURIComponent).join("/");
        if (iconThemeRevision > 0 && path.indexOf(userIconsPath) === 0)
            return url + "?theme=" + iconThemeRevision;
        return url;
    }

    function trustedIconUrl(iconName) {
        const value = String(iconName || "");
        if (!value || value.length > 128 || !/^[A-Za-z0-9]/.test(value) || /[^A-Za-z0-9_.-]/.test(value))
            return "";
        const found = iconIndex[value];
        if (typeof found === "string" && found !== "")
            return indexedIconUrl(found);
        if (appLibrary && typeof appLibrary.iconSource === "function") {
            const provided = String(appLibrary.iconSource(value) || "");
            if (value === "application-x-executable")
                return provided;
            const generic = String(appLibrary.iconSource("") || "");
            if (provided !== "" && provided !== generic)
                return provided;
        }
        return "";
    }

    function hasThemeIcon(iconName) {
        const value = String(iconName || "");
        if (!value || value.length > 128 || !/^[A-Za-z0-9]/.test(value) || /[^A-Za-z0-9_.-]/.test(value))
            return false;
        if (trustedIconUrl(value) !== "")
            return true;
        return Quickshell.iconPath(value, true) !== "";
    }

    function iconSource(iconName) {
        const value = String(iconName || "");
        if (appLibrary && typeof appLibrary.iconSource === "function") {
            const provided = appLibrary.iconSource(value);
            if (provided)
                return provided;
        }
        if (value.indexOf("file://") === 0 || value.indexOf("image://") === 0)
            return value;
        if (value.charAt(0) === "/")
            return "file://" + value.split("/").map(encodeURIComponent).join("/");
        const found = iconIndex[value];
        if (typeof found === "string" && found.indexOf(userIconsPath) === 0)
            return indexedIconUrl(found);
        const themed = Quickshell.iconPath(value || "application-x-executable", true);
        if (themed !== "")
            return themed;
        if (typeof found === "string" && found)
            return indexedIconUrl(found);
        return Quickshell.iconPath("application-x-executable", true);
    }

    function refreshIcons() {
        if (appLibrary && typeof appLibrary.refreshIcons === "function") {
            appLibrary.refreshIcons();
        } else if (iconScanner.running) {
            iconRefreshPending = true;
        } else {
            iconScanner.running = true;
        }
    }

    function iconRank(path) {
        const lower = path.toLowerCase();
        if (lower.endsWith(".svg"))
            return 1000000;
        const base = lower.endsWith(".png") ? 10000 : 0;
        const sizeMatch = lower.match(/\/([0-9]+)x[0-9]+\//);
        return base + (sizeMatch ? Number(sizeMatch[1]) : 0);
    }

    function loadIconIndex(text) {
        const next = ({});
        const ranks = ({});
        const paths = String(text || "").split("\n");
        let count = 0;
        for (let index = 0; index < paths.length; index++) {
            const path = paths[index];
            if (!path || path.length > 1024)
                continue;
            const file = path.slice(path.lastIndexOf("/") + 1);
            const dot = file.lastIndexOf(".");
            const name = dot > 0 ? file.slice(0, dot) : "";
            if (!name)
                continue;
            const rank = iconRank(path);
            if (!Object.prototype.hasOwnProperty.call(next, name)) {
                if (count >= 4096)
                    continue;
                next[name] = path;
                ranks[name] = rank;
                count++;
            } else if (rank > ranks[name]) {
                next[name] = path;
                ranks[name] = rank;
            }
        }
        iconIndex = next;
    }

    function handleIconRevision(text) {
        const parts = String(text || "").trim().split(/\s+/);
        const linksRev = parts.length >= 2 ? parts[1] : "";
        if (!iconRevisionInitialized) {
            iconRevisionInitialized = true;
            lastIconLinksRevision = linksRev;
            return;
        }
        iconThemeRevision++;
        if (linksRev === "" || linksRev !== lastIconLinksRevision || Object.keys(iconIndex).length === 0) {
            lastIconLinksRevision = linksRev;
            refreshIcons();
        }
    }

    function scheduleIconRefresh() {
        // Packages can place icons after their desktop entries. Retry briefly
        // after the list settles, including if the host already has a scan busy.
        iconRefreshesRemaining = 3;
        iconRefreshRetry.restart();
    }

    function launchRequest(desktopId) {
        const entry = entryForId(desktopId);
        if (!entry)
            return null;
        const fileId = StartLogic.desktopFileId(entry.id);
        if (fileId === "")
            return null;
        return {
            "entry": entry,
            "fileId": fileId,
            "expectedWindowId": AppIdentity.expectedWindowId(entry),
            "webAppHost": AppIdentity.webAppHost(entry),
            "runInTerminal": entry.runInTerminal === true
        };
    }

    function launchWithHelper(request, mode, controlReported) {
        try {
            Quickshell.execDetached(["bash", launchHelperPath, mode, controlReported === true ? "1" : "0", request.fileId, request.expectedWindowId, request.webAppHost, request.runInTerminal ? "1" : "0"]);
            return true;
        } catch (error) {
            return false;
        }
    }

    function launch(desktopId, floating) {
        const request = launchRequest(desktopId);
        if (!request)
            return false;
        if (floating === true)
            return launchWithHelper(request, "floating", true);
        try {
            Quickshell.execDetached(["uwsm-app", "--", "gtk-launch", "--", request.fileId]);
            return true;
        } catch (error) {
            return false;
        }
    }

    function launchFromPointer(desktopId, modifiers) {
        const request = launchRequest(desktopId);
        if (!request)
            return false;
        return launchWithHelper(request, "auto", AppIdentity.controlPressed(modifiers));
    }

    function launchPlace(uri, modifiers, fromPointer) {
        if (!uri)
            return false;
        const control = AppIdentity.controlPressed(modifiers);
        const mode = fromPointer ? "auto" : control ? "floating" : "normal";
        try {
            Quickshell.execDetached(["bash", launchHelperPath, mode, control ? "1" : "0", "org.gnome.Nautilus.desktop", "org.gnome.Nautilus", "", "0", String(uri)]);
            return true;
        } catch (error) {
            return false;
        }
    }

    function reindex() {
        const hidden = ({});
        for (const id in configuredHiddenEntryIds)
            hidden[id] = true;
        for (const id in desktopHiddenEntryIds)
            hidden[id] = true;
        applicationIndex = StartLogic.indexEntries(entries, hidden);
        indexRevision++;
    }

    function search(query) {
        return StartLogic.filter(applicationIndex, query);
    }

    function loadConfiguredHides(text) {
        configuredHiddenEntryIds = StartLogic.idSet(text);
        reindex();
        revision++;
    }

    function loadDesktopHides(text) {
        desktopHiddenEntryIds = StartLogic.idSet(text, true);
        reindex();
        revision++;
    }

    function currentDesktopNames() {
        return [Quickshell.env("XDG_CURRENT_DESKTOP"), Quickshell.env("XDG_SESSION_DESKTOP"), Quickshell.env("DESKTOP_SESSION")].filter(function (value) {
            return String(value || "") !== "";
        }).join(":");
    }

    property Connections applicationChanges: Connections {
        target: DesktopEntries.applications

        function onValuesChanged() {
            root.reindex();
            root.revision++;
            root.hiddenScanDebounce.restart();
            root.scheduleIconRefresh();
        }
    }

    property FileView configuredHides: FileView {
        path: root.omarchyPath + "/default/omarchy/launcher.hides"
        watchChanges: true
        printErrors: false

        onLoaded: root.loadConfiguredHides(text())
        onFileChanged: reload()
        onLoadFailed: root.loadConfiguredHides("")
    }

    property Process desktopHideScanner: Process {
        command: ["bash", root.hiddenScannerPath, root.currentDesktopNames()]
        stdout: StdioCollector {
            onStreamFinished: root.loadDesktopHides(text)
        }
    }

    property Timer hiddenScanDebounce: Timer {
        interval: 250
        onTriggered: if (!root.desktopHideScanner.running)
            root.desktopHideScanner.running = true
    }

    property Timer iconRefreshRetry: Timer {
        interval: 1000
        repeat: true
        onTriggered: {
            root.iconRefreshesRemaining--;
            if (root.iconRefreshesRemaining <= 0)
                stop();
            root.refreshIcons();
        }
    }

    property FileView iconRevisionFile: FileView {
        path: root.iconRevisionPath
        watchChanges: true
        printErrors: false

        onLoaded: root.handleIconRevision(text())
        onFileChanged: reload()
        onLoadFailed: root.iconRevisionInitialized = true
    }

    property Timer iconScannerWatchdog: Timer {
        interval: 8000
        running: root.iconScanner.running
        onTriggered: root.iconScanner.running = false
    }

    property Process iconScanner: Process {
        command: ["bash", root.iconScannerPath]
        stdout: StdioCollector {
            onStreamFinished: root.loadIconIndex(text)
        }
        onExited: {
            if (root.iconRefreshPending) {
                root.iconRefreshPending = false;
                root.refreshIcons();
            }
        }
    }

    Component.onCompleted: {
        reindex();
        desktopHideScanner.running = true;
        refreshIcons();
    }
}
