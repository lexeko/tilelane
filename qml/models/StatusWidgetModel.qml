pragma ComponentBehavior: Bound

import QtQuick
import "../StatusWidgetLogic.js" as StatusWidgetLogic

Item {
    id: root

    property var config: ({})
    property var registry: null
    readonly property var widgets: registry && registry.widgets ? registry.widgets : ({})
    property alias model: entries
    property alias trayModel: trayEntries
    property int revision: 0

    function syncList(listModel, desired) {
        let changed = false;
        for (let index = 0; index < desired.length; index++) {
            let found = -1;
            for (let current = index; current < listModel.count; current++) {
                if (listModel.get(current).key === desired[index].key) {
                    found = current;
                    break;
                }
            }
            if (found < 0) {
                listModel.insert(index, desired[index]);
                changed = true;
            } else {
                if (found !== index) {
                    listModel.move(found, index, 1);
                    changed = true;
                }
                if (!StatusWidgetLogic.sameRecord(listModel.get(index), desired[index])) {
                    listModel.set(index, desired[index]);
                    changed = true;
                }
            }
        }
        while (listModel.count > desired.length) {
            listModel.remove(listModel.count - 1);
            changed = true;
        }
        return changed;
    }

    function sync() {
        const partitioned = StatusWidgetLogic.partitionRecords(config, widgets);
        const barChanged = syncList(entries, partitioned.bar);
        const trayChanged = syncList(trayEntries, partitioned.tray);
        if (barChanged || trayChanged)
            revision++;
    }

    visible: false
    onConfigChanged: sync()
    onWidgetsChanged: sync()
    Component.onCompleted: sync()

    ListModel {
        id: entries
        dynamicRoles: true
    }

    ListModel {
        id: trayEntries
        dynamicRoles: true
    }
}
