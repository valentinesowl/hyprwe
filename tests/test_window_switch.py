"""ALT + Tab (config/hypr/keybindings.lua), run in Lua against a fake compositor."""
import shutil
import subprocess

import pytest

HARNESS = r"""
local binds, events, poll = {}, {}, nil
local alt, clock = false, 0
local windows, active, moved = {}, nil, {}
local function add(name, ws, fullscreen, special)
    clock = clock + 1
    windows[name] = { address = name, workspace = { id = ws, special = special or false },
                      fullscreen = fullscreen or 0, hidden = false, seen = clock }
end
local function focus(name)
    clock = clock + 1
    windows[name].seen = clock
    active = name
    events["window.active"](windows[name])
end
local function noop() return setmetatable({}, { __index = function() return noop end, __call = noop }) end
hl = {
    bind = function(keys, action) binds[keys] = action end,
    on = function(name, fn) events[name] = fn end,
    define_submap = function() end,
    is_key_down = function(key) return alt and key == "Alt_L" end,
    timer = function(fn)
        local on = true
        poll = function() if on then fn() end end
        return { set_enabled = function(_, value) on = value end }
    end,
    get_active_window = function() return active and windows[active] end,
    get_window = function(address) return windows[address:gsub("^address:", "")] end,
    get_windows = function()
        local list = {}
        for _, w in pairs(windows) do list[#list + 1] = w end
        table.sort(list, function(a, b) return a.seen > b.seen end)
        for i, w in ipairs(list) do w.focus_history_id = i - 1 end
        return list
    end,
    dispatch = function(act) act() end,
    dsp = setmetatable({
        focus = function(to) return function() focus((to.window:gsub("^address:", ""))) end end,
        window = setmetatable({
            move = function(to) return function()
                local name = to.window:gsub("^address:", "")
                assert(to.workspace == "empty" and to.follow == false)
                windows[name].workspace.id = 50
                moved[#moved + 1] = name
            end end,
        }, { __index = function() return noop end }),
    }, { __index = function() return noop end }),
}
hl.dsp.workspace = { toggle_special = noop }
dofile(arg[1])
local function tab(keys) alt = true; for _, key in ipairs(keys) do binds[key]() end; alt = false; poll() end
local NEXT, BACK = "ALT + Tab", "ALT + SHIFT + Tab"
"""

CASES = {
    "a game sharing the workspace moves away as it is, and comes back": """
        add("term", 1); add("game", 1, 2); focus("term"); focus("game")
        tab({ NEXT }); assert(active == "term" and moved[1] == "game" and windows.game.fullscreen == 2)
        tab({ NEXT }); assert(active == "game" and #moved == 1)""",
    "a game on its own workspace stays where it is": """
        add("term", 1); add("game", 2, 2); focus("term"); focus("game")
        tab({ NEXT }); assert(active == "term" and #moved == 0)""",
    "windows passed on the way do not count as used": """
        add("a", 1); add("b", 1); add("c", 1); focus("a"); focus("b"); focus("c")
        tab({ NEXT, NEXT }); assert(active == "a", active)
        tab({ NEXT }); assert(active == "c", active)""",
    "shift goes back": """
        add("a", 1); add("b", 1); add("c", 1); focus("a"); focus("b"); focus("c")
        tab({ NEXT, NEXT, BACK }); assert(active == "b", active)""",
    "the scratchpad is left alone, a single window does nothing": """
        add("pad", -99, 0, true); add("game", 1, 2); focus("pad"); focus("game")
        tab({ NEXT }); assert(active == "game" and #moved == 0)""",
    "a closed window is not offered": """
        add("a", 1); add("b", 1); add("c", 1); focus("a"); focus("b"); focus("c")
        events["window.close"](windows.b); windows.b = nil
        tab({ NEXT }); assert(active == "a", active)""",
    "no windows at all": "tab({ NEXT }); assert(active == nil)",
}


@pytest.mark.skipif(not shutil.which("lua"), reason="lua is not installed")
@pytest.mark.parametrize("name", CASES)
def test_alt_tab(repo, tmp_path, name):
    script = tmp_path / "case.lua"
    script.write_text(HARNESS + CASES[name].replace("tab({ NEXT }); assert(active == nil)",
                                                    "poll = function() end; tab({ NEXT }); assert(active == nil)"))
    done = subprocess.run(["lua", str(script), str(repo / "config/hypr/keybindings.lua")],
                          capture_output=True, text=True)
    assert done.returncode == 0, done.stderr
