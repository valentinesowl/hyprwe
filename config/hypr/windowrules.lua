-- Inspect windows with `hyprctl clients`. Effects are applied in order.
hl.window_rule({ match = { class = ".*" }, tile = true })
hl.window_rule({ match = { class = "^(kitty)$" }, suppress_event = "maximize" })
hl.window_rule({ match = { class = "^(xdg-desktop-portal-gtk)$" }, no_initial_focus = true })
hl.window_rule({
    match = { class = "^(firefox|librewolf|zen|chromium|google-chrome|brave-browser|vivaldi-stable|mpv|vlc|Celluloid|io.github.celluloid)$" },
    idle_inhibit = "fullscreen",
})
