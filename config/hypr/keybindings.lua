local terminal = "kitty"
local file_manager = "dolphin"
local browser = "firefox"
-- The desktop shell (config/quickshell/hwe) answers these over IPC.
local shell = "quickshell ipc -c hwe call "
local launcher = shell .. "picker apps"

local function bind(keys, action, description, flags)
    local options = flags or {}
    options.description = description
    hl.bind(keys, action, options)
end

-- Core apps and window actions.
bind("SUPER + T", hl.dsp.exec_cmd(terminal), "Terminal (kitty)")
bind("SUPER + N", hl.dsp.exec_cmd(file_manager), "File manager (Dolphin)")
bind("SUPER + B", hl.dsp.exec_cmd(browser), "Web browser")
bind("SUPER + R", hl.dsp.exec_cmd(launcher), "Application launcher")
bind("SUPER + A", hl.dsp.exec_cmd("hwe center"), "hyprwe command center")
bind("SUPER + Q", hl.dsp.window.close(), "Close window")
bind("SUPER + V", hl.dsp.window.float(), "Toggle floating")
bind("SUPER + F", hl.dsp.window.fullscreen(), "Fullscreen")
bind("SUPER + SHIFT + P", hl.dsp.window.pseudo(), "Pseudo-tile")
bind("SUPER + J", hl.dsp.layout("togglesplit"), "Toggle dwindle split")
bind("SUPER + L", hl.dsp.exec_cmd("hyprlock"), "Lock session")
bind("SUPER + Escape", hl.dsp.exec_cmd("hyprlock"), "Lock session")
bind("SUPER + SHIFT + R", hl.dsp.exec_cmd("hyprctl reload"), "Reload Hyprland config")
bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("hwe theme pick"), "Pick theme")
bind("SUPER + SHIFT + W", hl.dsp.exec_cmd("hwe wall pick"), "Pick wallpaper")
bind("SUPER + SHIFT + E", hl.dsp.exec_cmd("hwe power"), "Session menu")
bind("SUPER + slash", hl.dsp.exec_cmd("hwe keys"), "Keybind cheatsheet")
bind("SUPER + C", hl.dsp.exec_cmd("hwe clip"), "Clipboard history")
bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("hyprpicker -a -f hex"), "Pick a screen colour")
bind("SUPER + ALT + R", hl.dsp.exec_cmd("hwe record"), "Record the whole screen")
bind("SUPER + ALT + S", hl.dsp.exec_cmd("hwe record region"), "Record a selected region")
bind("SUPER + SHIFT + Q", hl.dsp.exit(), "Exit Hyprland session")
bind("SUPER + SPACE", hl.dsp.exec_cmd("hyprctl switchxkblayout current next"), "Cycle keyboard layout", { locked = true, submap_universal = true })
bind("SUPER + Return", hl.dsp.exec_cmd(shell .. "fog answer"), "Answer the notification")
bind("SUPER + SHIFT + N", hl.dsp.exec_cmd(shell .. "fog quiet"), "Do not disturb")

-- Screenshots.
bind("Print", hl.dsp.exec_cmd("hwe screenshot screen"), "Whole screen to clipboard")
bind("SHIFT + Print", hl.dsp.exec_cmd("hwe screenshot region"), "Region to clipboard")
bind("SUPER + Print", hl.dsp.exec_cmd("hwe screenshot file"), "Region to file")
bind("SUPER + SHIFT + Print", hl.dsp.exec_cmd("hwe screenshot annotate"), "Annotate region")
bind("SUPER + P", hl.dsp.exec_cmd("hwe screenshot annotate"), "Annotate region")

-- Volume, microphone and brightness go to the shell's right edge, which shows the
-- level it sets. Without the shell the same keys still work, silently.
local function level(keys, call, fallback, description, repeating)
    bind(keys, hl.dsp.exec_cmd(shell .. "levels " .. call .. " || " .. fallback), description,
        { repeating = repeating, locked = true })
end
level("XF86AudioRaiseVolume", "up vol", "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+", "Raise volume", true)
level("XF86AudioLowerVolume", "down vol", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", "Lower volume", true)
level("XF86AudioMute", "mute vol", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", "Mute audio", false)
level("XF86AudioMicMute", "mute mic", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", "Mute microphone", false)
level("XF86MonBrightnessUp", "up light", "brightnessctl -q set 5%+", "Raise brightness", true)
level("XF86MonBrightnessDown", "down light", "brightnessctl -q set 5%-", "Lower brightness", true)

bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), "Play or pause media", { locked = true })
bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), "Pause media", { locked = true })
bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), "Next media track", { locked = true })
bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), "Previous media track", { locked = true })

local directions = { left = "left", right = "right", up = "up", down = "down" }
for key, direction in pairs(directions) do
    bind("SUPER + " .. key, hl.dsp.focus({ direction = direction }), "Move focus " .. direction)
    bind("SUPER + CTRL + " .. key, hl.dsp.window.move({ direction = direction }), "Move window " .. direction)
end

-- ALT + Tab: windows by last use, on any workspace. While Alt is held each Tab goes one
-- further; `trail` is the order at the first press. Only the window Alt is released on
-- counts as used, so the order is kept here: focus_history_id counts every one passed.
-- A fullscreen window in the way moves to an empty workspace as it is: uncovering the
-- target would take a game out of fullscreen.
local trail, step, watch
local used = {} -- addresses, the last used first
local function mark_used(address)
    for i, known in ipairs(used) do
        if known == address then table.remove(used, i) break end
    end
    table.insert(used, 1, address)
end
hl.on("window.active", function(window)
    if window and not trail then mark_used("address:" .. window.address) end
end)
hl.on("window.close", function(window)
    for i, known in ipairs(used) do
        if window and known == "address:" .. window.address then table.remove(used, i) break end
    end
end)
local function recent_windows()
    local windows, rank = {}, {}
    for _, window in ipairs(hl.get_windows({ mapped = true })) do
        if not window.hidden and not (window.workspace and window.workspace.special) then
            local address = "address:" .. window.address
            windows[#windows + 1] = address
            rank[address] = #used + 1 + window.focus_history_id
        end
    end
    for i, address in ipairs(used) do rank[address] = i end
    table.sort(windows, function(a, b) return rank[a] < rank[b] end)
    return windows
end
-- Polled: Hyprland drops a release bind on Alt once another key came in between.
local function forget_when_alt_is_up()
    if hl.is_key_down("Alt_L") or hl.is_key_down("Alt_R") then return end
    if trail then mark_used(trail[step]) end
    trail = nil
    watch:set_enabled(false)
end
local function switch_window(direction)
    local current = hl.get_active_window()
    local here = current and "address:" .. current.address
    if not trail then
        trail = recent_windows()
        step = trail[1] == here and 1 or 0
        if watch then watch:set_enabled(true)
        else watch = hl.timer(forget_when_alt_is_up, { timeout = 30, type = "repeat" }) end
    end
    if #trail == 0 then return end
    step = (step - 1 + direction) % #trail + 1
    local target = hl.get_window(trail[step])
    if not target then trail = nil return end
    if current and current.fullscreen > 0 and here ~= trail[step]
        and current.workspace.id == target.workspace.id then
        hl.dispatch(hl.dsp.window.move({ window = here, workspace = "empty", follow = false }))
    end
    hl.dispatch(hl.dsp.focus({ window = trail[step] }))
end
bind("ALT + Tab", function() switch_window(1) end, "Last used window")
bind("ALT + SHIFT + Tab", function() switch_window(-1) end, "Window before that")

for workspace = 1, 10 do
    local key = tostring(workspace % 10)
    local target = tostring(workspace)
    bind("SUPER + " .. key, hl.dsp.focus({ workspace = target }), "Switch to workspace " .. target)
    bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = target }), "Move window to workspace " .. target)
end

bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "e+1" }), "Next workspace")
bind("SUPER + mouse_up", hl.dsp.focus({ workspace = "e-1" }), "Previous workspace")
bind("SUPER + X", hl.dsp.workspace.toggle_special("magic"), "Toggle scratchpad")
bind("SUPER + SHIFT + X", hl.dsp.window.move({ workspace = "special:magic" }), "Move window to scratchpad")

local function session_command(action, slot)
    return string.format("hwe session %s %d", action, slot)
end

bind("SUPER + S", hl.dsp.exec_cmd("hwe session mode"), "Session save/restore mode")
hl.define_submap("session", "reset", function()
    for slot = 1, 9 do
        bind(tostring(slot), hl.dsp.exec_cmd(session_command("save", slot)), "Save session slot " .. slot)
        bind("SHIFT + " .. slot, hl.dsp.exec_cmd(session_command("restore", slot)), "Restore session slot " .. slot)
    end
    bind("SUPER + S", hl.dsp.submap("reset"), "Finish session mode")
    bind("Escape", hl.dsp.submap("reset"), "Cancel session mode")
    bind("catchall", hl.dsp.submap("reset"), "Cancel session mode on unrelated input")
end)

bind("SUPER + mouse:272", hl.dsp.window.drag(), "Drag window", { mouse = true })
bind("SUPER + mouse:273", hl.dsp.window.resize(), "Resize window", { mouse = true })
