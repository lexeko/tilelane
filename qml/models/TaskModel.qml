pragma ComponentBehavior: Bound

import QtQuick
import "../AppIdentity.js" as AppIdentity
import "../WorkspaceLogic.js" as WorkspaceLogic

Item {
    id: root

    required property var sourceModel
    required property int sourceRevision
    required property var applicationCatalog
    required property int applicationRevision
    property var minimizedOrigins: ({})
    property alias model: tasks

    function recordAt(index) {
        const value = sourceModel.get(index);
        const address = String(value.address || "");
        const workspaceId = Number(value.workspaceId || 0);
        const taskWorkspaceId = workspaceId > 0 ? workspaceId : Number(value.taskWorkspaceId || minimizedOrigins[address] || 0);
        return {
            "address": address,
            "title": String(value.title || ""),
            "appId": String(value.appId || ""),
            "className": String(value.className || ""),
            "initialClass": String(value.initialClass || ""),
            "desktopEntryId": String(value.desktopEntryId || ""),
            "terminalPrograms": String(value.terminalPrograms || "[]"),
            "active": value.active === true,
            "urgent": value.urgent === true,
            "minimized": value.minimized === true,
            "fullscreen": value.fullscreen === true,
            "maximized": value.maximized === true,
            "floating": value.floating === true,
            "taskWorkspaceId": taskWorkspaceId,
            "orderKey": Number(value.orderKey || index + 1)
        };
    }

    function rebuild() {
        const records = [];
        for (let index = 0; index < sourceModel.count; index++)
            records.push(recordAt(index));
        const taskRecords = AppIdentity.taskRecords(records, record => applicationCatalog.identityFor(record));

        const grouped = taskRecords.length > 1 && taskRecords[0].taskWorkspaceId !== taskRecords[taskRecords.length - 1].taskWorkspaceId;

        // Move existing delegates as workspaces change, preserving the lane's
        // scroll position and each window's button identity.
        for (let taskIndex = 0; taskIndex < taskRecords.length; taskIndex++) {
            const task = taskRecords[taskIndex];
            const firstInGroup = taskIndex === 0 || taskRecords[taskIndex - 1].taskWorkspaceId !== task.taskWorkspaceId;
            task.workspaceLabel = grouped && firstInGroup ? WorkspaceLogic.label(task.taskWorkspaceId) : "";
            let currentIndex = taskIndex;
            while (currentIndex < tasks.count && tasks.get(currentIndex).address !== task.address)
                currentIndex++;
            if (currentIndex === tasks.count) {
                tasks.insert(taskIndex, task);
            } else {
                if (currentIndex !== taskIndex)
                    tasks.move(currentIndex, taskIndex, 1);
                for (const role in task) {
                    if (tasks.get(taskIndex)[role] !== task[role])
                        tasks.setProperty(taskIndex, role, task[role]);
                }
            }
        }
        while (tasks.count > taskRecords.length)
            tasks.remove(tasks.count - 1);
    }

    visible: false

    onSourceRevisionChanged: rebuild()
    onApplicationRevisionChanged: rebuild()
    onMinimizedOriginsChanged: rebuild()
    Component.onCompleted: rebuild()

    ListModel {
        id: tasks

        dynamicRoles: true
    }
}
