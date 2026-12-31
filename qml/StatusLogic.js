.pragma library

function clampFraction(value) {
    const number = Number(value);
    if (!isFinite(number))
        return 0;
    return Math.max(0, Math.min(1, number));
}

function wifiIcon(connected, strength) {
    if (!connected)
        return "󰤮";
    const icons = ["󰤯", "󰤟", "󰤢", "󰤥", "󰤨"];
    const index = Math.max(0, Math.min(4, Math.ceil(clampFraction(strength) * 5) - 1));
    return icons[index];
}

function batteryIcon(present, percentage, charging, fullyCharged, thresholdActive) {
    if (!present)
        return "";
    const chargingIcons = ["󰢜", "󰂆", "󰂇", "󰂈", "󰢝", "󰂉", "󰢞", "󰂊", "󰂋", "󰂅"];
    const defaultIcons = ["󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
    const index = Math.max(0, Math.min(9, Math.floor(clampFraction(percentage) * 10)));
    if (thresholdActive)
        return defaultIcons[index];
    if (fullyCharged)
        return "󰂅";
    return charging ? chargingIcons[index] : defaultIcons[index];
}

function trayItemNamed(item, name) {
    if (!item)
        return false;
    var expected = String(name || "").toLowerCase();
    return [item.id, item.title, item.tooltipTitle].some(function (value) {
        return String(value || "").toLowerCase().indexOf(expected) !== -1;
    });
}

function activeTrayItems(items, passiveStatus, excludedNames) {
    const values = items || [];
    const excluded = excludedNames || [];
    const result = [];
    for (let index = 0; index < values.length; index++) {
        const item = values[index];
        if (!item || item.status === passiveStatus)
            continue;
        let owned = false;
        for (let nameIndex = 0; nameIndex < excluded.length; nameIndex++) {
            if (trayItemNamed(item, excluded[nameIndex])) {
                owned = true;
                break;
            }
        }
        if (!owned)
            result.push(item);
    }
    return result;
}

function trayItemId(item) {
    return item ? String(item.id || "") : "";
}

function trayDisplayName(item) {
    if (!item)
        return "Unknown";
    const title = String(item.title || "").trim();
    if (title)
        return title;
    const tooltip = String(item.tooltipTitle || "").trim();
    if (tooltip)
        return tooltip;
    const id = String(item.id || "");
    const slash = id.lastIndexOf("/");
    return slash !== -1 ? id.substring(slash + 1) : (id || "Unknown");
}

function normalizeIdList(values) {
    if (!Array.isArray(values))
        return [];
    const seen = {};
    const out = [];
    for (let index = 0; index < values.length; index++) {
        const id = String(values[index] || "");
        if (!id || seen[id])
            continue;
        seen[id] = true;
        out.push(id);
    }
    return out;
}

function trayBuckets(items, passiveStatus, excludedNames, pinnedIds, hiddenIds) {
    const all = activeTrayItems(items, passiveStatus, excludedNames);
    const pinnedList = normalizeIdList(pinnedIds);
    const hiddenList = normalizeIdList(hiddenIds);
    const pinned = [];
    const drawer = [];
    const hidden = [];
    for (let index = 0; index < all.length; index++) {
        const item = all[index];
        const id = trayItemId(item);
        if (hiddenList.indexOf(id) !== -1)
            hidden.push(item);
        else if (pinnedList.indexOf(id) !== -1)
            pinned.push(item);
        else
            drawer.push(item);
    }
    pinned.sort(function (left, right) {
        return pinnedList.indexOf(trayItemId(left)) - pinnedList.indexOf(trayItemId(right));
    });
    return {
        all: all,
        pinned: pinned,
        drawer: drawer,
        hidden: hidden
    };
}

function toggleTrayPin(pinnedIds, hiddenIds, itemId) {
    const id = String(itemId || "");
    const pinned = normalizeIdList(pinnedIds);
    const hidden = normalizeIdList(hiddenIds);
    if (!id)
        return {pinned: pinned, hidden: hidden};
    const pinnedIndex = pinned.indexOf(id);
    if (pinnedIndex !== -1) {
        pinned.splice(pinnedIndex, 1);
    } else {
        pinned.push(id);
        const hiddenIndex = hidden.indexOf(id);
        if (hiddenIndex !== -1)
            hidden.splice(hiddenIndex, 1);
    }
    return {pinned: pinned, hidden: hidden};
}

function toggleTrayHide(pinnedIds, hiddenIds, itemId) {
    const id = String(itemId || "");
    const pinned = normalizeIdList(pinnedIds);
    const hidden = normalizeIdList(hiddenIds);
    if (!id)
        return {pinned: pinned, hidden: hidden};
    const hiddenIndex = hidden.indexOf(id);
    if (hiddenIndex !== -1) {
        hidden.splice(hiddenIndex, 1);
    } else {
        hidden.push(id);
        const pinnedIndex = pinned.indexOf(id);
        if (pinnedIndex !== -1)
            pinned.splice(pinnedIndex, 1);
    }
    return {pinned: pinned, hidden: hidden};
}

function pinTrayItemAt(pinnedIds, hiddenIds, itemId, targetIndex) {
    const id = String(itemId || "");
    const pinned = normalizeIdList(pinnedIds);
    const hidden = normalizeIdList(hiddenIds);
    if (!id)
        return {pinned: pinned, hidden: hidden};
    const hiddenIndex = hidden.indexOf(id);
    if (hiddenIndex !== -1)
        hidden.splice(hiddenIndex, 1);
    const existingIndex = pinned.indexOf(id);
    let insertAt = isFinite(Number(targetIndex)) ? Math.max(0, Math.min(pinned.length, Number(targetIndex))) : pinned.length;
    if (existingIndex !== -1) {
        pinned.splice(existingIndex, 1);
        if (existingIndex < insertAt)
            insertAt--;
        insertAt = Math.max(0, Math.min(pinned.length, insertAt));
    }
    pinned.splice(insertAt, 0, id);
    return {pinned: pinned, hidden: hidden};
}

function unpinTrayItem(pinnedIds, hiddenIds, itemId) {
    const id = String(itemId || "");
    const pinned = normalizeIdList(pinnedIds);
    const hidden = normalizeIdList(hiddenIds);
    if (!id)
        return {pinned: pinned, hidden: hidden};
    const existingIndex = pinned.indexOf(id);
    if (existingIndex !== -1)
        pinned.splice(existingIndex, 1);
    return {pinned: pinned, hidden: hidden};
}

function updateTraySettings(config, pinnedIds, hiddenIds) {
    if (!config || typeof config !== "object" || Array.isArray(config))
        return false;
    if (!config.bar || typeof config.bar !== "object" || Array.isArray(config.bar))
        return false;
    if (!config.bar.layout || typeof config.bar.layout !== "object" || Array.isArray(config.bar.layout))
        return false;
    const pinned = normalizeIdList(pinnedIds);
    const hidden = normalizeIdList(hiddenIds);
    const sections = ["left", "centerBegin", "center", "centerEnd", "right", "tray"];
    let changed = false;
    for (let s = 0; s < sections.length; s++) {
        const list = config.bar.layout[sections[s]];
        if (!Array.isArray(list))
            continue;
        for (let i = 0; i < list.length; i++) {
            const entry = list[i];
            const id = typeof entry === "string" ? entry : entry && typeof entry.id === "string" ? entry.id : "";
            if (id !== "omarchy.tray")
                continue;
            const next = typeof entry === "object" && entry !== null ? Object.assign({}, entry) : {id: "omarchy.tray"};
            next.id = "omarchy.tray";
            next.pinned = pinned.slice(0);
            next.hidden = hidden.slice(0);
            if (JSON.stringify(entry) !== JSON.stringify(next)) {
                list[i] = next;
                changed = true;
            }
            return changed;
        }
    }
    return false;
}
