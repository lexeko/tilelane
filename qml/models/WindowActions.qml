pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../TaskLogic.js" as TaskLogic

QtObject {
    id: root

    required property var windowModel
    property var capabilities: null
    property var fallbackOrigins: ({})
    property var observedOrigins: ({})
    property bool originsLoaded: false
    readonly property string originsPath: Quickshell.statePath("tilelane-minimized-v1.json")

    onFallbackOriginsChanged: rebuildModeCandidates()

    function activeDockCandidateIds() {
        const active = [];
        for (const monitor of Hyprland.monitors.values) {
            const workspace = monitor.activeWorkspace;
            if (workspace && TaskLogic.validWorkspaceId(workspace.id))
                active.push(String(workspace.id));
        }

        const ids = [];
        for (const address in fallbackOrigins) {
            const origin = String(fallbackOrigins[address]);
            if (active.indexOf(origin) === -1 || ids.indexOf(Number(origin)) !== -1)
                continue;
            const record = windowModel.recordFor(address);
            const source = windowModel.toplevelFor(address);
            if (record && record.workspaceName === TaskLogic.minimizedWorkspace && source && TaskLogic.canAppearInOmarchyDock(source.wayland))
                ids.push(Number(origin));
        }
        return ids.sort((first, second) => first - second);
    }

    function rebuildModeCandidates() {
        if (!windowModel || !modeMonitor)
            return;
        const ids = activeDockCandidateIds();
        if (JSON.stringify(ids) !== JSON.stringify(modeMonitor.workspaceIds))
            modeMonitor.workspaceIds = ids;
    }

    function migrateOwnedToDock(workspaceId) {
        for (const address in fallbackOrigins) {
            if (String(fallbackOrigins[address]) !== String(workspaceId))
                continue;
            const record = windowModel.recordFor(address);
            const source = windowModel.toplevelFor(address);
            if (!record || record.workspaceName !== TaskLogic.minimizedWorkspace || !source || !TaskLogic.canAppearInOmarchyDock(source.wayland))
                continue;
            const ipc = source.lastIpcObject || ({});
            const code = TaskLogic.dockMigrationCode(address, workspaceId, ipc.tags);
            if (code === "")
                continue;
            try {
                Hyprland.dispatch(TaskLogic.withoutCursorWarp(code));
            } catch (error) {
                Quickshell.execDetached(["hyprctl", "eval", "return hl.dispatch(" + TaskLogic.withoutCursorWarp(code) + ")"]);
            }
        }
    }

    function copyOrigins() {
        const result = ({});
        for (const address in fallbackOrigins)
            result[address] = fallbackOrigins[address];
        return result;
    }

    function renumberOrigins(targets) {
        const next = copyOrigins();
        let changed = false;
        for (const address in next) {
            const target = targets[next[address]];
            if (target && observedOrigins[address] === true) {
                next[address] = String(target);
                changed = true;
            }
        }
        if (changed) {
            fallbackOrigins = next;
            persistOrigins();
        }
    }

    function rememberOrigin(address, workspaceName) {
        const normalized = TaskLogic.normalizeAddress(address);
        const workspace = String(workspaceName || "");
        if (!TaskLogic.validAddress(normalized) || workspace === "" || workspace === TaskLogic.minimizedWorkspace)
            return false;

        const next = copyOrigins();
        if (next[normalized] === undefined || observedOrigins[normalized] !== true)
            next[normalized] = workspace;
        fallbackOrigins = next;
        const seen = ({});
        for (const key in observedOrigins)
            seen[key] = observedOrigins[key];
        // The move is asynchronous. Ordinary window updates can arrive before
        // it reaches the hidden workspace; they must not look like a restore.
        seen[normalized] = false;
        observedOrigins = seen;
        persistOrigins();
        return true;
    }

    function forgetOrigin(address) {
        const normalized = TaskLogic.normalizeAddress(address);
        if (fallbackOrigins[normalized] === undefined)
            return;

        const next = copyOrigins();
        delete next[normalized];
        fallbackOrigins = next;
        const seen = ({});
        for (const key in observedOrigins) {
            if (key !== normalized)
                seen[key] = observedOrigins[key];
        }
        observedOrigins = seen;
        persistOrigins();
    }

    function persistOrigins() {
        if (originsLoaded)
            originsFile.setText(TaskLogic.serializeOrigins(fallbackOrigins));
    }

    function loadOrigins(text) {
        const saved = TaskLogic.parseOrigins(text);
        const merged = ({});
        for (const address in saved)
            merged[address] = saved[address];
        // A click can race the initial asynchronous read. The current session's
        // origin is authoritative when that happens.
        for (const address in fallbackOrigins)
            merged[address] = fallbackOrigins[address];
        fallbackOrigins = merged;
        originsLoaded = true;
        reconcileOrigins();
        persistOrigins();
    }

    function fallback(action, address, workspaceName) {
        const code = TaskLogic.fallbackCode(action, address, workspaceName);
        if (code === "")
            return false;

        Quickshell.execDetached(["hyprctl", "eval", "return hl.dispatch(" + TaskLogic.withoutCursorWarp(code) + ")"]);
        return true;
    }

    function activateExact(address, workspaceName) {
        const commands = TaskLogic.activationDispatches(address, workspaceName);
        if (commands.length === 0)
            return false;

        try {
            Hyprland.dispatch(TaskLogic.pointerStableDispatch(commands));
            return true;
        } catch (error) {
            return fallback("activate", address, "");
        }
    }

    function restoreExact(address, workspaceName) {
        const commands = TaskLogic.restoreDispatches(address, workspaceName);
        if (commands.length === 0)
            return false;

        try {
            Hyprland.dispatch(TaskLogic.pointerStableDispatch(commands));
            return true;
        } catch (error) {
            return fallback("restore", address, workspaceName);
        }
    }

    function invoke(address, action) {
        const record = windowModel.recordFor(address);
        const source = windowModel.toplevelFor(address);
        if (!record || !source)
            return false;
        const targetAddress = TaskLogic.normalizeAddress(record.address || address);

        if (action === "activate" && record.minimized)
            action = "restore";
        if (action === "activate")
            return activateExact(targetAddress, record.workspaceName || String(record.workspaceId || ""));

        if (action === "restore" && record.workspaceName === TaskLogic.omarchyMinimizedWorkspace) {
            const workspace = fallbackOrigins[targetAddress] || TaskLogic.restoreWorkspaceForMonitor(record.monitorName, Hyprland.monitors.values, Hyprland.focusedMonitor);
            return workspace !== "" && restoreExact(targetAddress, workspace);
        }

        const wayland = source.wayland || null;
        try {
            if (action === "close" && wayland) {
                wayland.close();
                return true;
            }
            if (action === "restore" && fallbackOrigins[targetAddress] === undefined && record.workspaceName !== TaskLogic.minimizedWorkspace && wayland) {
                wayland.minimized = false;
                return activateExact(targetAddress, record.workspaceName || String(record.workspaceId || ""));
            }
        } catch (error) {
            // A handle may disappear between the click and this call. The
            // exact-address fallback below is asynchronous and equally guarded.
        }

        if (action === "minimize") {
            if (capabilities && capabilities.nativeMinimize && TaskLogic.validAddress(targetAddress) && TaskLogic.canMinimizeToOmarchyDock(record, wayland)) {
                const ipc = source.lastIpcObject || ({});
                const code = TaskLogic.nativeDockMinimizeCode(targetAddress, record.workspaceId, ipc.tags);
                if (code !== "") {
                    try {
                        Hyprland.dispatch(TaskLogic.withoutCursorWarp(code));
                    } catch (error) {
                        Quickshell.execDetached(["hyprctl", "eval", "return hl.dispatch(" + TaskLogic.withoutCursorWarp(code) + ")"]);
                    }
                    return true;
                }
            }
            if (!rememberOrigin(targetAddress, record.workspaceName || String(record.workspaceId || "")))
                return false;
            const queued = fallback("minimize", targetAddress, "");
            if (!queued)
                forgetOrigin(targetAddress);
            return queued;
        }
        if (action === "restore") {
            const origin = fallbackOrigins[targetAddress];
            return origin !== undefined && restoreExact(targetAddress, origin);
        }
        return fallback(action, targetAddress, "");
    }

    function toggle(address) {
        const record = windowModel.recordFor(address);
        if (!record)
            return false;
        return invoke(address, TaskLogic.primaryAction(record.active, record.minimized));
    }

    function reconcileOrigins() {
        if (!originsLoaded || !windowModel.initialized)
            return;

        const next = copyOrigins();
        const seen = ({});
        for (const address in observedOrigins)
            seen[address] = observedOrigins[address];
        let changed = false;
        let seenChanged = false;
        for (const address in next) {
            const record = windowModel.recordFor(address);
            const confirmedMinimized = record && TaskLogic.isMinimizedWorkspace(record.workspaceName);
            if (confirmedMinimized && seen[address] !== true) {
                seen[address] = true;
                seenChanged = true;
            }
            // Only this session's unconfirmed move has a false marker. Saved
            // entries must match a hidden window once its details are ready.
            const pending = seen[address] === false;
            if (!record || (!pending && record.workspaceName && !confirmedMinimized)) {
                delete next[address];
                delete seen[address];
                changed = true;
                seenChanged = true;
            }
        }
        if (seenChanged)
            observedOrigins = seen;
        if (changed) {
            fallbackOrigins = next;
            persistOrigins();
        }
    }

    function restoreOwnedWindows() {
        for (const address in fallbackOrigins) {
            const record = windowModel.recordFor(address);
            if (record && TaskLogic.isMinimizedWorkspace(record.workspaceName))
                fallback("recover", address, fallbackOrigins[address]);
        }
        fallbackOrigins = ({});
    }

    property FileView originsFile: FileView {
        path: root.originsPath
        atomicWrites: true
        printErrors: false

        onLoaded: root.loadOrigins(text())
        onLoadFailed: function (error) {
            root.loadOrigins("");
        }
    }

    property WorkspaceModeMonitor modeMonitor: WorkspaceModeMonitor {
        available: root.capabilities !== null && root.capabilities.workspaceLayout
        onFloating: function (workspaceId) {
            root.migrateOwnedToDock(workspaceId);
        }
    }

    property Timer modeCandidateDelay: Timer {
        interval: 100
        onTriggered: root.rebuildModeCandidates()
    }

    property Connections workspaceEvents: Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (["workspace", "workspacev2", "focusedmon", "moveworkspace", "moveworkspacev2", "configreloaded"].indexOf(event.name) !== -1)
                root.modeCandidateDelay.restart();
        }
    }

    property Connections modelChanges: Connections {
        target: root.windowModel

        function onRevisionChanged() {
            root.reconcileOrigins();
            root.rebuildModeCandidates();
        }

        function onInitializedChanged() {
            root.reconcileOrigins();
            root.rebuildModeCandidates();
        }
    }

    Component.onCompleted: rebuildModeCandidates()
    Component.onDestruction: restoreOwnedWindows()
}
