.pragma library

var layoutSections = ["left", "centerBegin", "center", "centerEnd", "right"];
var allLayoutSections = ["left", "centerBegin", "center", "centerEnd", "right", "tray"];
var informationSections = ["centerBegin", "center", "centerEnd"];

function presentation(id) {
    if (["omarchy.agents", "omarchy.bluetooth", "omarchy.network", "omarchy.audio", "omarchy.monitor"].indexOf(id) !== -1)
        return "panel";
    if (id === "omarchy.power") return "power";
    if (id === "omarchy.clock") return "clock";
    if (id === "omarchy.tray") return "tray";
    if (id === "omarchy.keyboard-layout") return "text";
    if (id === "omarchy.weather") return "weather";
    return "native";
}

function isMovable(id) {
    return typeof id === "string" && id !== "" && id !== "omarchy.clock";
}

function entryId(entry) {
    return typeof entry === "string" ? entry : entry && typeof entry.id === "string" ? entry.id : "";
}

function widgetSettings(config, id) {
    var target = typeof id === "string" ? id : "";
    if (!target)
        return {id: ""};
    var layout = config && config.layout ? config.layout : {};
    for (var sectionIndex = 0; sectionIndex < allLayoutSections.length; sectionIndex++) {
        var entries = Array.isArray(layout[allLayoutSections[sectionIndex]]) ? layout[allLayoutSections[sectionIndex]] : [];
        for (var entryIndex = 0; entryIndex < entries.length; entryIndex++) {
            var entry = entries[entryIndex];
            if (entryId(entry) === target)
                return entry && typeof entry === "object" ? entry : {id: target};
        }
    }
    return {id: target};
}

function partitionRecords(config, registry) {
    var layout = config && config.layout ? config.layout : {};
    var widgets = registry || {};
    var bar = [];
    var tray = [];
    var occurrences = {};
    allLayoutSections.forEach(function (section) {
        var entries = Array.isArray(layout[section]) ? layout[section] : [];
        entries.forEach(function (entry, sectionIndex) {
            var id = entryId(entry);
            // Tilelane supplies these surfaces itself, including the Start
            // menu's indicators. Do not instantiate duplicate native widgets.
            if (!id || ["omarchy.menu", "omarchy.workspaces", "omarchy.indicators"].indexOf(id) !== -1 || !widgets[id])
                return;
            // The tray cannot host itself inside its own drawer.
            if (section === "tray" && id === "omarchy.tray")
                return;
            var metadata = widgets[id].metadata || {};
            var occurrence = occurrences[id] || 0;
            if (occurrence > 0 && metadata.allowMultiple !== true)
                return;
            occurrences[id] = occurrence + 1;
            var settings = Object.assign({}, metadata.defaults || {}, typeof entry === "object" ? entry : {}, {id: id});
            var groupName = id === "omarchy.clock" ? "clock" : section === "tray" ? "tray" : informationSections.indexOf(section) !== -1 ? "information" : "controls";
            var record = {
                key: id + ":" + occurrence,
                widgetId: id,
                section: section,
                sectionIndex: sectionIndex,
                groupName: groupName,
                presentation: presentation(id),
                movable: isMovable(id),
                settingsJson: JSON.stringify(settings)
            };
            if (groupName === "tray")
                tray.push(record);
            else
                bar.push(record);
        });
    });
    // Keep configured order within each group, with the clock at the edge.
    var orderedBar = ["controls", "information", "clock"].reduce(function (ordered, group) {
        return ordered.concat(bar.filter(function (record) { return record.groupName === group; }));
    }, []);
    return {
        bar: orderedBar,
        tray: tray
    };
}

function records(config, registry) {
    return partitionRecords(config, registry).bar;
}

function trayRecords(config, registry) {
    return partitionRecords(config, registry).tray;
}

function hasConfiguredWidget(config, registry, id) {
    var target = typeof id === "string" ? id : "";
    if (!target)
        return false;
    var partitioned = partitionRecords(config, registry);
    return partitioned.bar.some(function (entry) { return entry.widgetId === target; }) ||
        partitioned.tray.some(function (entry) { return entry.widgetId === target; });
}

function sameRecord(left, right) {
    return left.key === right.key && left.widgetId === right.widgetId && left.section === right.section && left.sectionIndex === right.sectionIndex && left.groupName === right.groupName && left.presentation === right.presentation && left.movable === right.movable && left.settingsJson === right.settingsJson;
}

function layoutOrderSignature(config, registry) {
    var partitioned = partitionRecords(config, registry);
    function summarize(list) {
        return list.map(function (item) {
            return item.key + "@" + item.section + ":" + item.sectionIndex;
        });
    }
    return JSON.stringify({
        bar: summarize(partitioned.bar),
        tray: summarize(partitioned.tray)
    });
}

function ownRoomTarget(candidates, axis, sourceKey) {
    if (!sourceKey)
        return null;
    for (var i = 0; i < candidates.length; i++) {
        var row = candidates[i];
        if (!row || row.key !== sourceKey)
            continue;
        var start = Number(row.x);
        var size = Number(row.width);
        if (isFinite(start) && isFinite(size) && size > 0 && axis >= start && axis <= start + size)
            return {slot: row.slot, key: row.key, zone: row.zone, groupName: row.groupName, section: row.section, sectionIndex: row.sectionIndex, after: false, ownRoom: true};
        return null;
    }
    return null;
}

function nearestEdge(candidates, axis) {
    var rows = Array.isArray(candidates) ? candidates : [];
    if (!isFinite(axis))
        return null;
    var best = null;
    for (var i = 0; i < rows.length; i++) {
        var row = rows[i];
        if (!row || !row.key)
            continue;
        var start = Number(row.x);
        var size = Number(row.width);
        if (!isFinite(start) || !isFinite(size) || size < 0)
            continue;
        var beforeDistance = Math.abs(axis - start);
        var afterDistance = Math.abs(axis - (start + size));
        var after = afterDistance < beforeDistance;
        var distance = after ? afterDistance : beforeDistance;
        if (!best || distance < best.distance) {
            best = {
                target: {
                    slot: row.slot,
                    key: row.key,
                    zone: row.zone,
                    groupName: row.groupName,
                    section: row.section,
                    sectionIndex: row.sectionIndex,
                    after: after,
                    ownRoom: false
                },
                distance: distance
            };
        }
    }
    return best;
}

function nearestDropTarget(candidates, axis, sourceKey) {
    var rows = Array.isArray(candidates) ? candidates : [];
    if (!isFinite(axis))
        return null;
    var own = ownRoomTarget(rows, axis, sourceKey);
    if (own)
        return own;
    var nearest = nearestEdge(rows, axis);
    return nearest ? nearest.target : null;
}

function trayDropZone(drawerRect, trayRect, chevronWidth) {
    if (!drawerRect || !trayRect)
        return null;
    var start = Number(drawerRect.x);
    var width = Number(drawerRect.width);
    var trayStart = Number(trayRect.x);
    var trayWidth = Number(trayRect.width);
    var chevron = Math.max(0, Number(chevronWidth) || 0);
    if (!isFinite(start) || !isFinite(width) || !isFinite(trayStart) || !isFinite(trayWidth))
        return null;
    var zoneStart = trayStart + chevron * 0.75;
    var zoneEnd = Math.max(start + width, trayStart + trayWidth);
    if (zoneEnd <= zoneStart)
        return null;
    return {
        x: zoneStart,
        width: zoneEnd - zoneStart
    };
}

function trayDropTarget(candidates, zone, axis, sourceKey) {
    if (!zone || !isFinite(axis))
        return null;
    var start = Number(zone.x);
    var end = start + Number(zone.width);
    if (!isFinite(start) || !isFinite(end) || axis < start || axis > end)
        return null;
    var rows = Array.isArray(candidates) ? candidates : [];
    var own = ownRoomTarget(rows, axis, sourceKey);
    if (own)
        return own;
    var nearest = nearestEdge(rows, axis);
    if (nearest)
        return nearest.target;
    return {
        slot: null,
        key: "",
        zone: "tray",
        groupName: "tray",
        section: "tray",
        sectionIndex: 0,
        after: true,
        ownRoom: false
    };
}

function shareKey(room) {
    if (!room)
        return "";
    if (room.zone === "tray")
        return "tray:" + room.index;
    return "bar:" + room.groupName + ":" + room.index;
}

function dropRoom(drop, source, barRows, trayRows, drawnKeys) {
    if (!source || !source.key)
        return null;
    var bars = Array.isArray(barRows) ? barRows : [];
    var trays = Array.isArray(trayRows) ? trayRows : [];
    var drawn = drawnKeys || null;

    function canonicalIndex(rows, index, groupName) {
        var idx = Math.max(0, Math.min(rows.length, index));
        while (idx > 0) {
            var previous = rows[idx - 1];
            if (!previous || previous.groupName !== groupName)
                break;
            if (previous.key === source.key || (drawn && !drawn[previous.key])) {
                idx--;
                continue;
            }
            break;
        }
        return idx;
    }

    var sourceRows = source.zone === "tray" ? trays : bars;
    var sourceListIndex = -1;
    for (var s = 0; s < sourceRows.length; s++) {
        if (sourceRows[s] && sourceRows[s].key === source.key) {
            sourceListIndex = s;
            break;
        }
    }
    var homeIndex = sourceListIndex >= 0 ? canonicalIndex(sourceRows, sourceListIndex, source.groupName) : 0;
    var home = {
        zone: source.zone,
        index: homeIndex,
        groupName: source.groupName,
        home: true,
        targetSection: source.section,
        targetSectionIndex: source.sectionIndex
    };

    if (!drop || drop.ownRoom || (drop.key && drop.key === source.key))
        return home;

    if (drop.zone === "tray") {
        if (source.widgetId === "omarchy.tray")
            return home;
        if (!drop.key) {
            var emptyIndex = canonicalIndex(trays, trays.length, "tray");
            return {
                zone: "tray",
                index: emptyIndex,
                groupName: "tray",
                home: home.zone === "tray" && emptyIndex === home.index,
                targetSection: "tray",
                targetSectionIndex: -1
            };
        }
        var trayAt = -1;
        for (var t = 0; t < trays.length; t++) {
            if (trays[t] && trays[t].key === drop.key) {
                trayAt = t;
                break;
            }
        }
        if (trayAt < 0)
            return home;
        var trayIndex = canonicalIndex(trays, trayAt + (drop.after ? 1 : 0), "tray");
        var traySectionIndex = drop.sectionIndex + (drop.after ? 1 : 0);
        return {
            zone: "tray",
            index: trayIndex,
            groupName: "tray",
            home: home.zone === "tray" && trayIndex === home.index,
            targetSection: "tray",
            targetSectionIndex: traySectionIndex
        };
    }

    // Bar drop target: never after clock.
    if (!drop.key) {
        var barFallbackIndex = 0;
        while (barFallbackIndex < bars.length && bars[barFallbackIndex].groupName !== "clock")
            barFallbackIndex++;
        var fallbackGroup = barFallbackIndex > 0 ? bars[barFallbackIndex - 1].groupName : "controls";
        var normalizedFallback = canonicalIndex(bars, barFallbackIndex, fallbackGroup);
        return {
            zone: "bar",
            index: normalizedFallback,
            groupName: fallbackGroup,
            home: home.zone === "bar" && home.groupName === fallbackGroup && normalizedFallback === home.index,
            targetSection: "right",
            targetSectionIndex: -1
        };
    }

    var barAt = -1;
    for (var b = 0; b < bars.length; b++) {
        if (bars[b] && bars[b].key === drop.key) {
            barAt = b;
            break;
        }
    }
    if (barAt < 0 || bars[barAt].groupName === "clock")
        return home;
    var targetGroup = bars[barAt].groupName;
    var rawIndex = barAt + (drop.after ? 1 : 0);
    var canonicalBarIndex = canonicalIndex(bars, rawIndex, targetGroup);
    var isHome = home.zone === "bar" && home.groupName === targetGroup && canonicalBarIndex === home.index;
    return {
        zone: "bar",
        index: canonicalBarIndex,
        groupName: targetGroup,
        home: isHome,
        targetSection: drop.section,
        targetSectionIndex: drop.sectionIndex + (drop.after ? 1 : 0)
    };
}

function fadeShares(shares, target, step) {
    var next = {};
    var others = 0;
    var current = shares || {};
    var keys = Object.keys(current);
    for (var i = 0; i < keys.length; i++) {
        var key = keys[i];
        if (key === target)
            continue;
        var share = Number(current[key]) - step;
        if (share > 0) {
            next[key] = share;
            others += share;
        }
    }
    if (target)
        next[target] = Math.max(0, 1 - others);
    return next;
}

function roomLengths(extent, shares) {
    var source = shares || {};
    var places = Object.keys(source);
    var raw = places.map(function (place) {
        return Number(extent) * Number(source[place]);
    });
    var lengths = {};
    var total = Math.round(raw.reduce(function (sum, value) { return sum + value; }, 0));
    var given = 0;
    for (var i = 0; i < places.length; i++) {
        lengths[places[i]] = Math.floor(raw[i]);
        given += lengths[places[i]];
    }
    var byRemainder = places.map(function (_place, at) { return at; });
    byRemainder.sort(function (a, b) {
        return (raw[b] - Math.floor(raw[b])) - (raw[a] - Math.floor(raw[a]));
    });
    for (var r = 0; r < total - given; r++)
        lengths[places[byRemainder[r]]]++;
    return lengths;
}

function moveEntry(config, move) {
    if (!config || typeof config !== "object" || Array.isArray(config))
        return false;
    if (!move || !move.from || !move.to)
        return false;
    var widgetId = String(move.from.widgetId || "");
    if (!isMovable(widgetId))
        return false;
    var fromSection = String(move.from.section || "");
    var toSection = String(move.to.section || "");
    if (allLayoutSections.indexOf(fromSection) === -1 || allLayoutSections.indexOf(toSection) === -1)
        return false;
    if (widgetId === "omarchy.tray" && toSection === "tray")
        return false;
    if (!config.bar || typeof config.bar !== "object" || Array.isArray(config.bar))
        return false;
    if (!config.bar.layout || typeof config.bar.layout !== "object" || Array.isArray(config.bar.layout))
        return false;
    var layout = config.bar.layout;
    if (!Array.isArray(layout[fromSection]))
        return false;
    var fromEntries = layout[fromSection];
    var fromIndex = Number(move.from.index);
    if (!isFinite(fromIndex) || fromIndex < 0 || fromIndex >= fromEntries.length)
        return false;
    if (entryId(fromEntries[fromIndex]) !== widgetId)
        return false;
    if (!Array.isArray(layout[toSection]))
        layout[toSection] = [];
    var toEntries = layout[toSection];
    var requestedTo = Number(move.to.index);
    var toIndex = isFinite(requestedTo) && requestedTo >= 0 ? Math.min(requestedTo, toEntries.length) : toEntries.length;
    var sameSection = fromEntries === toEntries;
    if (sameSection && fromIndex < toIndex)
        toIndex -= 1;
    if (sameSection && fromIndex === toIndex)
        return false;
    var moved = fromEntries.splice(fromIndex, 1)[0];
    toEntries.splice(toIndex, 0, moved);
    return true;
}

function manifestEntryPoint(text) {
    try {
        var manifest = JSON.parse(text);
        var path = manifest.entryPoints && manifest.entryPoints.barWidget;
        if (typeof path !== "string" || path === "" || path[0] === "/" || /[\\%?#]/.test(path) || path.split("/").indexOf("..") !== -1)
            return "";
        return path;
    } catch (error) {
        return "";
    }
}
