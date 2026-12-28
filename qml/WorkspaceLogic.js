.pragma library
.import "TaskLogic.js" as TaskLogic

function validId(value) {
    const id = Number(value);
    return isFinite(id) && Math.floor(id) === id && id >= 1 && id <= 2147483647 ? id : 0;
}

function blockOf(id) {
    return Math.floor((validId(id) - 1) / 10);
}

function label(id) {
    return validId(id) > 0 ? String((Number(id) - 1) % 10 + 1) : "";
}

function parseBlocks(text) {
    const blocks = ({});
    const lines = String(text || "").split("\n");
    for (let index = 0; index < lines.length; index++) {
        const fields = lines[index].split("\t");
        if (fields.length < 3 || !/^\d+$/.test(fields[0]) || !fields[1] || !fields[2])
            continue;
        const block = Number(fields[0]);
        if (block <= 214748363)
            blocks[fields[1]] = block;
    }
    return blocks;
}

function monitorBlock(blocks, values, monitorName) {
    if (Object.prototype.hasOwnProperty.call(blocks, monitorName))
        return blocks[monitorName];
    return Math.max(0, blockOf(activeIdForMonitor(values, monitorName)));
}

function monitorWorkspaceIds(values, defaultCount, block, monitorName) {
    if (!monitorName)
        return [];
    const base = block * 10;
    const ids = workspaceIds([], defaultCount).map(function (id) { return base + id; });
    const guests = [];
    values = values || [];
    for (let index = 0; index < values.length; index++) {
        const workspace = values[index];
        const id = validId(workspace ? workspace.id : 0);
        if (id === 0)
            continue;
        if (blockOf(id) === block) {
            if (ids.indexOf(id) === -1)
                ids.push(id);
        } else if (workspace.monitor && workspace.monitor.name === monitorName && guests.indexOf(id) === -1) {
            guests.push(id);
        }
    }
    ids.sort(function (left, right) { return left - right; });
    guests.sort(function (left, right) { return left - right; });
    return ids.concat(guests);
}

function focusCommand(id, block, monitorName) {
    const target = validId(id);
    if (!target || !monitorName)
        return "";
    if (blockOf(target) === block)
        return "o.workspaces.focus(" + label(target) + ", " + TaskLogic.luaString(monitorName) + ")";
    return 'hl.dsp.focus({ workspace = "' + target + '" })';
}

// A drop rotates the occupied workspace numbers. The compositor keeps each
// workspace object, including its layout, windows and focus, in one piece.
function reorderCommand(ids, block, monitor, origins) {
    if (!monitor || ids.length < 2)
        return null;
    const targets = {};
    const hidden = [];
    for (let i = 0; i < ids.length; i++) {
        const id = ids[i];
        if (!id || validId(id) !== id || blockOf(id) !== block || targets[id])
            return null;
        targets[id] = ids[i === 0 ? ids.length - 1 : i - 1];
    }
    for (const address in origins) {
        const id = validId(origins[address]);
        if (targets[id] && TaskLogic.validAddress(address))
            hidden.push("[" + TaskLogic.luaString(address) + "]=" + id);
    }

    // A fully minimized group can outlive its regular workspace. Only allow
    // an absent ID when a hidden window still claims it. Check ownership in
    // the compositor because monitors can change during a drag.
    const code = `
local ids = {${ids.join(",")}}
local monitor = ${TaskLogic.luaString(monitor)}
local origins = {${hidden.join(",")}}
local targets = {${ids.map(id => "[" + id + "]=" + targets[id]).join(",")}}
local minimized, tags = {}, {}
for _, w in ipairs(hl.get_windows()) do
    local ws = w.workspace
    if ws and ws.name == "${TaskLogic.minimizedWorkspace}" and origins[w.address] then
        minimized[origins[w.address]] = true
    elseif ws and ws.name == "${TaskLogic.omarchyMinimizedWorkspace}" then
        for _, tag in ipairs(w.tags or {}) do
            local id = tonumber(tag:match("^omarchy%-minimized%-from%-(%d+)$"))
            if targets[id] then
                minimized[id] = true
                table.insert(tags, {window = "address:" .. w.address, old = tag, new = "omarchy-minimized-from-" .. targets[id]})
            end
        end
    end
end
for _, id in ipairs(ids) do
    local ws = hl.get_workspace(id)
    if ws then
        assert(not ws.special and ws.monitor and ws.monitor.name == monitor, "workspace changed monitors")
    else
        assert(minimized[id], "workspace disappeared")
    end
end

local spare = 1000
while hl.get_workspace(spare) or targets[spare] do spare = spare + 1 end
local moves = {}
local function move(from, to)
    local ws = hl.get_workspace(from)
    if not ws then return end
    hl.dispatch(hl.dsp.workspace.change_id({workspace = tostring(from), id = to}))
    assert(ws.id == to, "workspace renumber failed")
    table.insert(moves, {from, to})
end
local ok, err = pcall(function()
    move(ids[1], spare)
    for i = 2, #ids do move(ids[i], ids[i - 1]) end
    move(spare, ids[#ids])
end)
if not ok then
    for i = #moves, 1, -1 do
        local pair = moves[i]
        hl.dispatch(hl.dsp.workspace.change_id({workspace = tostring(pair[2]), id = pair[1]}))
    end
    error(err)
end
for _, item in ipairs(tags) do
    hl.dispatch(hl.dsp.window.tag({window = item.window, tag = "-" .. item.old}))
    hl.dispatch(hl.dsp.window.tag({window = item.window, tag = "+" .. item.new}))
end
`;
    return {code: code, targets: targets};
}

function workspaceIds(values, defaultCount) {
    const count = Math.max(1, Math.min(10, Math.round(Number(defaultCount || 5))));
    const ids = [];
    for (let id = 1; id <= count; id++)
        ids.push(id);

    values = values || [];
    for (let index = 0; index < values.length; index++) {
        const id = validId(values[index] ? values[index].id : 0);
        if (id > 0 && ids.indexOf(id) === -1)
            ids.push(id);
    }
    ids.sort(function (left, right) {
        return left - right;
    });
    return ids;
}

function sourceFor(values, id) {
    values = values || [];
    for (let index = 0; index < values.length; index++) {
        if (Number(values[index] ? values[index].id : 0) === id)
            return values[index];
    }
    return null;
}

function activeIdForMonitor(values, monitorName) {
    if (!monitorName)
        return 0;
    values = values || [];
    for (let index = 0; index < values.length; index++) {
        const workspace = values[index];
        if (workspace && workspace.active === true && workspace.monitor && workspace.monitor.name === monitorName)
            return Math.max(0, Number(workspace.id) || 0);
    }
    return 0;
}

function records(values, focusedId, defaultCount) {
    const result = [];
    const ids = workspaceIds(values, defaultCount);
    for (let index = 0; index < ids.length; index++) {
        const id = ids[index];
        const source = sourceFor(values, id);
        const monitor = source ? source.monitor : null;
        const toplevels = source && source.toplevels ? source.toplevels.values || [] : [];
        result.push({
            "id": id,
            "name": source ? String(source.name || id) : String(id),
            "focused": id === Number(focusedId || 0),
            "active": source ? source.active === true : false,
            "urgent": source ? source.urgent === true : false,
            "fullscreen": source ? source.hasFullscreen === true : false,
            "occupied": toplevels.length > 0,
            "monitorName": monitor ? String(monitor.name || "") : ""
        });
    }
    return result;
}

function sameRecord(left, right) {
    return left.id === right.id && left.name === right.name && left.focused === right.focused && left.active === right.active && left.urgent === right.urgent && left.fullscreen === right.fullscreen && left.occupied === right.occupied && left.monitorName === right.monitorName;
}
