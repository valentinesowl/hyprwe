-- Inspect windows with `hyprctl clients`. Effects are applied in order.
-- Games by class: Proton names them steam_app_<id>, plain Wine after the .exe.
local games = "steam_app_.*|gamescope|.+[.]exe"

-- Everything opens tiled, except Steam and games: their launchers, dialogs and
-- fixed-size windows break when stretched, so they keep the size they ask for.
hl.window_rule({ match = { class = "negative:^(steam|" .. games .. ")$" }, tile = true })
-- Steam's main window is tiled all the same. It maps itself anew now and then, and a
-- moment of fixed size is enough to float it for good; max_size overrides that hint.
hl.window_rule({ match = { class = "^(steam)$", title = "^(Steam)$" }, tile = true, max_size = "99999 99999" })
hl.window_rule({ match = { class = "^(kitty)$" }, suppress_event = "maximize" })
hl.window_rule({ match = { class = "^(xdg-desktop-portal-gtk)$" }, no_initial_focus = true })
hl.window_rule({
    match = { class = "^(firefox|librewolf|zen|chromium|google-chrome|brave-browser|vivaldi-stable|mpv|vlc|Celluloid|io.github.celluloid)$" },
    idle_inhibit = "fullscreen",
})
-- A gamepad is not input to the idle timer: without this the screen locks mid-game.
hl.window_rule({ match = { class = "^(steam|" .. games .. ")$" }, idle_inhibit = "fullscreen" })
-- A windowed game is not see-through like the theme's other windows.
hl.window_rule({ match = { class = "^(" .. games .. ")$" }, opacity = "1.0 1.0 1.0" })
