local variables = {
    XDG_CURRENT_DESKTOP = "Hyprland",
    XDG_SESSION_DESKTOP = "Hyprland",
    XDG_SESSION_TYPE = "wayland",
    QT_QPA_PLATFORM = "wayland;xcb",
    QT_QPA_PLATFORMTHEME = "qt6ct",
    QT_WAYLAND_DISABLE_WINDOWDECORATION = "1",
    QT_AUTO_SCREEN_SCALE_FACTOR = "1",
    GDK_BACKEND = "wayland,x11",
    MOZ_ENABLE_WAYLAND = "1",
    -- In order of preference: an SDL built without Wayland (many games ship one) falls
    -- back to X11 instead of failing to start. SDL older than 2.0.16 cannot read a list.
    SDL_VIDEODRIVER = "wayland,x11",
    CLUTTER_BACKEND = "wayland",
    _JAVA_AWT_WM_NONREPARENTING = "1",
    XCURSOR_SIZE = "24",
    HYPRCURSOR_SIZE = "24",
}

local detection = io.popen("systemd-detect-virt 2>/dev/null")
if detection then
    local virt = detection:read("*l")
    detection:close()
    if virt and virt ~= "" and virt ~= "none" then
        variables.LIBGL_ALWAYS_SOFTWARE = "1"
    end
end

for name, value in pairs(variables) do
    hl.env(name, value)
end
