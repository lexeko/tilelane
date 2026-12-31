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

const compact = logic.compactCommand([11, 13, 15], 11, 1, 'DP-1', { '0xabc': '13' });
assert.deepEqual({ ...compact.targets }, { 13: 12, 15: 13 });
assert.equal(compact.key, '13>12,15>13');
assert.equal(logic.compactCommand([11, 13], 12, 1, 'DP-1', {}), null);
assert.equal(logic.compactCommand([11, 13], 11, 1, '', {}), null);

const compactScript = `
local first, third, fifth, blocker = {}, {}, {}, {}
local spaces, windows, calls, failAt
local function reset()
    spaces = { [11] = first, [13] = third, [15] = fifth }
    for id, ws in pairs(spaces) do ws.id, ws.monitor = id, {name = "DP-1"} end
    windows, calls, failAt = {}, 0, nil
end
local function dispatch(cmd)
    if cmd.tag then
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
local function runCompact() ${compact.code} end
local function original()
    assert(spaces[11] == first and spaces[13] == third and spaces[15] == fifth)
    assert(not spaces[12] and not spaces[14])
end

reset()
windows = {{workspace = {name = "special:minimized"}, address = "0xdef", tags = {"omarchy-minimized-from-15"}}}
runCompact()
assert(spaces[11] == first and spaces[12] == third and spaces[13] == fifth and not spaces[15])
assert(third.id == 12 and fifth.id == 13 and windows[1].tags[1] == "omarchy-minimized-from-13")

-- Rollback if a later move fails.
for i = 1, 2 do
    reset()
    failAt = i
    assert(not pcall(runCompact))
    original()
end

-- Abort if destination 12 is already in use in Hyprland or by a minimized window.
reset()
spaces[12] = blocker
blocker.id, blocker.monitor = 12, {name = "DP-1"}
assert(not pcall(runCompact) and calls == 0)
reset()
windows = {{workspace = {name = "special:minimized"}, address = "0xdef", tags = {"omarchy-minimized-from-12"}}}
assert(not pcall(runCompact) and calls == 0)

-- Abort if source changed monitors or disappeared without a minimized window.
reset()
third.monitor.name = "eDP-1"
assert(not pcall(runCompact) and calls == 0)
reset()
spaces[13] = nil
assert(not pcall(runCompact) and calls == 0)

-- Succeed when source 13 is represented only by a Tilelane-minimized window.
windows = {{workspace = {name = "special:tilelane-minimized"}, address = "0xabc"}}
runCompact()
assert(spaces[11] == first and not spaces[12] and spaces[13] == fifth and fifth.id == 13)
`;
const compactResult = spawnSync('lua', ['-'], { input: compactScript, encoding: 'utf8' });
assert.equal(compactResult.status, 0, compactResult.stderr || String(compactResult.error));
console.log('Workspace renumbering and compaction passed for swaps, shifts, gaps, minimized groups and rollback');
