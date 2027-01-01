// Exercise the same Lua transaction that Hyprland runs on drop.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const { spawnSync } = require('node:child_process');

function load(file, imports = {}) {
  const source = fs.readFileSync(path.join(__dirname, '../qml', file), 'utf8');
  vm.runInNewContext(source.replace(/^\.(pragma|import).*$/gm, ''), imports);
  return imports;
}
const logic = load('WorkspaceLogic.js', { TaskLogic: load('TaskLogic.js') });
const plan = ids => logic.reorderCommand(ids, 1, 'DP-1', { '0xabc': '12' });
for (const ids of [[], [11], [11, 11], [11, 2], [12, 21], [11, '12'], [11, 12.5]]) {
  assert.equal(plan(ids), null);
}
const swap = plan([12, 11]);
const right = plan([11, 12, 14]);
const left = plan([14, 12, 11]);
assert.deepEqual({ ...swap.targets }, { 11: 12, 12: 11 });
assert.deepEqual({ ...right.targets }, { 11: 14, 12: 11, 14: 12 });

const script = `
local first, second, fourth, other = {}, {}, {}, {}
local spaces, windows, calls, failAt
local function reset()
    spaces = { [11] = first, [12] = second, [14] = fourth, [1000] = other }
    for id, ws in pairs(spaces) do ws.id, ws.monitor = id, {name = "DP-1"} end
    windows, calls, failAt = {}, 0, nil
end
local function dispatch(cmd)
    if cmd.tag then
        assert(cmd.window == "address:0xdef")
        local tags = windows[1].tags
        if cmd.tag:sub(1, 1) == "-" then
            assert(table.remove(tags) == cmd.tag:sub(2))
        else
            table.insert(tags, cmd.tag:sub(2))
        end
        return
    end
    calls = calls + 1
    if calls == failAt then return end
    local from, to = tonumber(cmd.workspace), cmd.id
    assert(not spaces[to] and spaces[from])
    spaces[to], spaces[from] = spaces[from], nil
    spaces[to].id = to
end
local function identity(cmd) return cmd end
hl = {
    get_windows = function() return windows end,
    get_workspace = function(id) return spaces[id] end,
    dsp = { workspace = {change_id = identity}, window = {tag = identity} },
    dispatch = dispatch
}
local function swap() ${swap.code} end
local function right() ${right.code} end
local function left() ${left.code} end
local function original()
    assert(spaces[11] == first and spaces[12] == second and spaces[14] == fourth)
    assert(spaces[1000] == other and not spaces[1001] and not spaces[13])
end
reset()
windows = {{workspace = {name = "special:minimized"}, address = "0xdef", tags = {"unrelated", "omarchy-minimized-from-12"}}}
swap()
assert(first.id == 12 and second.id == 11 and windows[1].tags[2] == "omarchy-minimized-from-11")
swap()
original()
right()
assert(first.id == 14 and second.id == 11 and fourth.id == 12)
left()
original()

for i = 1, 4 do
    reset()
    failAt = i
    assert(not pcall(right))
    original()
end
reset()
second.monitor.name = "eDP-1"
assert(not pcall(swap) and calls == 0)
spaces[12] = nil
assert(not pcall(swap) and calls == 0)
windows = {{workspace = {name = "special:tilelane-minimized"}, address = "0xabc"}}
swap()
assert(first.id == 12 and not spaces[11])
`;
const result = spawnSync('lua', ['-'], { input: script, encoding: 'utf8' });
assert.equal(result.status, 0, result.stderr || String(result.error));

// Reordering across unoccupied gap slots: dragging 13 onto empty 12 vacates 13;
// dragging 14 onto empty 12 across multi-slot gap (12, 13) vacates both 13 and 14;
// dragging 13 onto an active empty 12 focuses 12 so the compositor vacates trailing 13.
const pathIntoGap = logic.reorderPath(13, 12, 1, [11, 13]);
assert.deepEqual({ ids: [...pathIntoGap.ids], emptyIds: [...pathIntoGap.emptyIds] }, { ids: [13, 12], emptyIds: [12] });
const moveIntoGap = logic.reorderCommand(pathIntoGap.ids, 1, 'DP-1', {}, pathIntoGap.emptyIds);
assert.deepEqual({ ...moveIntoGap.targets }, { 13: 12, 12: 13 });

const pathMultiGap = logic.reorderPath(14, 12, 1, [11, 14]);
assert.deepEqual({ ids: [...pathMultiGap.ids], emptyIds: [...pathMultiGap.emptyIds] }, { ids: [14, 13, 12], emptyIds: [13, 12] });
const moveMultiGap = logic.reorderCommand(pathMultiGap.ids, 1, 'DP-1', {}, pathMultiGap.emptyIds);
assert.deepEqual({ ...moveMultiGap.targets }, { 14: 12, 13: 14, 12: 13 });

const gapScript = `
local first, third, fourth, activeEmpty, intruder = {}, {}, {}, {}, {}
local spaces, windows, focused, calls
local function reset()
    spaces = { [11] = first, [13] = third }
    first.id, first.monitor, first.windows = 11, {name = "DP-1"}, 1
    third.id, third.monitor, third.windows = 13, {name = "DP-1"}, 1
    windows, focused, calls = {}, nil, 0
end
local function dispatch(cmd)
    if cmd.workspace and cmd.id then
        calls = calls + 1
        local from, to = tonumber(cmd.workspace), cmd.id
        assert(not spaces[to] and spaces[from])
        spaces[to], spaces[from] = spaces[from], nil
        spaces[to].id = to
    elseif cmd.workspace then
        focused = cmd.workspace
    end
end
local function identity(cmd) return cmd end
hl = {
    get_windows = function() return windows end,
    get_workspace = function(id) return spaces[id] end,
    get_workspaces = function()
        local list = {}
        for _, ws in pairs(spaces) do table.insert(list, ws) end
        return list
    end,
    dsp = { workspace = {change_id = identity}, window = {tag = identity}, focus = identity },
    dispatch = dispatch
}
local function runIntoGap() ${moveIntoGap.code} end
local function runMultiGap() ${moveMultiGap.code} end

-- Case 1: Empty 12 does not exist in Hyprland -> 13 moves to 12, 13 vacates.
reset()
runIntoGap()
assert(spaces[11] == first and spaces[12] == third and not spaces[13] and focused == nil)

-- Case 2: Active empty 12 exists with 0 windows -> 13 moves to 12, empty moves to 13, focus shifts to 12 so 13 vacates.
reset()
activeEmpty.id, activeEmpty.monitor, activeEmpty.windows = 12, {name = "DP-1"}, 0
spaces[12] = activeEmpty
runIntoGap()
assert(spaces[11] == first and spaces[12] == third and spaces[13] == activeEmpty and focused == "12")

-- Case 3: Multi-slot gap (12, 13 empty): 14 moves to 12, both 13 and 14 vacate.
reset()
spaces = { [11] = first, [14] = fourth }
fourth.id, fourth.monitor, fourth.windows = 14, {name = "DP-1"}, 1
runMultiGap()
assert(spaces[11] == first and spaces[12] == fourth and not spaces[13] and not spaces[14] and focused == nil)

-- Case 4: Abort if planned empty slot 12 unexpectedly gained a window mid-drag.
reset()
intruder.id, intruder.monitor, intruder.windows = 12, {name = "DP-1"}, 1
spaces[12] = intruder
assert(not pcall(runIntoGap) and calls == 0)

-- Case 5: Abort if planned empty slot 12 has a minimized window.
reset()
windows = {{workspace = {name = "special:minimized"}, address = "0xdef", tags = {"omarchy-minimized-from-12"}}}
assert(not pcall(runIntoGap) and calls == 0)
`;
const gapResult = spawnSync('lua', ['-'], { input: gapScript, encoding: 'utf8' });
assert.equal(gapResult.status, 0, gapResult.stderr || String(gapResult.error));
console.log('Workspace renumbering passed for swaps, shifts, empty gaps, minimized groups and rollback');
