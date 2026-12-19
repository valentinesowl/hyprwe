"""Static guards for the Hyprland 0.57 Lua migration."""
import re

import pytest


def test_entry_point_requires_each_module_and_personal_layer_last(repo):
    entry = (repo / "config/hypr/hyprland.lua").read_text()
    modules = ["environment", "monitors", "appearance", "theme", "input",
               "keybindings", "windowrules", "session-layout", "autostart"]
    positions = [entry.index(f'require("{module}")') for module in modules]
    assert positions == sorted(positions)
    assert entry.index('require(config_home .. "/hwe/hypr")') > positions[-1]


@pytest.mark.parametrize("module", ["environment", "monitors", "appearance", "input",
                                    "keybindings", "windowrules", "session-layout", "autostart"])
def test_system_modules_have_no_legacy_hyprlang(repo, module):
    text = (repo / f"config/hypr/{module}.lua").read_text()
    for directive in ("source =", "exec-once", "$mainMod", "windowrule =", "layerrule ="):
        assert directive not in text


def test_software_gl_is_scoped_to_virtual_machines(repo):
    text = (repo / "config/hypr/environment.lua").read_text()
    assert 'io.popen("systemd-detect-virt 2>/dev/null")' in text
    assert 'virt ~= "none"' in text
    assert 'variables.LIBGL_ALWAYS_SOFTWARE = "1"' in text
    assert text.index("systemd-detect-virt") < text.index("for name, value in pairs(variables)")


def test_sdl_prefers_wayland_and_falls_back_to_x11(repo):
    text = (repo / "config/hypr/environment.lua").read_text()
    assert 'SDL_VIDEODRIVER = "wayland,x11"' in text


def test_windows_open_tiled_and_kitty_does_not_maximize(repo):
    rules = (repo / "config/hypr/windowrules.lua").read_text()
    assert 'match = { class = "negative:^(steam|" .. games .. ")$" }, tile = true' in rules
    assert 'title = "^(Steam)$" }, tile = true, max_size = "99999 99999"' in rules
    assert 'hl.window_rule({ match = { class = "^(kitty)$" }, suppress_event = "maximize" })' in rules
    assert "float = true" not in rules


def test_games_are_told_from_ordinary_windows(repo):
    rules = (repo / "config/hypr/windowrules.lua").read_text()
    games = re.search(r'^local games = "(.+)"$', rules, re.M).group(1)
    for cls in ("steam_app_2694490", "steam_app_default", "gamescope", "launcher.exe"):
        assert re.fullmatch(games, cls)
    for cls in ("kitty", "firefox", "steam", "com.microsoft.VSCode"):
        assert not re.fullmatch(games, cls)


def test_a_fullscreen_game_holds_off_the_lock(repo):
    rules = (repo / "config/hypr/windowrules.lua").read_text()
    assert 'match = { class = "^(steam|" .. games .. ")$" }, idle_inhibit = "fullscreen"' in rules


def test_variable_refresh_stays_off_by_default(repo):
    # Seen on an ASUS VG32VQR with NVIDIA: black through a cutscene that was being drawn,
    # back as soon as vrr was set to 0.
    for module in ("appearance", "windowrules", "monitors"):
        text = (repo / f"config/hypr/{module}.lua").read_text()
        assert "vrr" not in text and "content =" not in text


def test_autostart_runs_only_from_the_start_event(repo):
    text = (repo / "config/hypr/autostart.lua").read_text()
    assert text.count('hl.on("hyprland.start"') == 1
    assert "config.reloaded" not in text
    assert "hl.exec_cmd" in text


def test_live_ipc_uses_only_lua_dispatchers(repo):
    text = (repo / "lib/theme.sh").read_text() + (repo / "lib/power.sh").read_text()
    text += (repo / "config/hypr/hypridle.conf").read_text()
    for old in ("dispatch exec ", "dispatch exit", "dispatch dpms "):
        assert old not in text
    assert "hl.dsp.exit()" in text
    assert text.count("hl.dsp.dpms") == 3


def test_animations_use_the_0_57_bezier_key(repo):
    static = (repo / "config/hypr/appearance.lua").read_text()
    template = (repo / "templates/hypr/theme.lua.j2").read_text()
    for text, curve in ((static, "wind"), (template, "fog")):
        assert ", curve =" not in text
        assert f'bezier = "{curve}"' in text
        assert 'bezier = "default"' in text


def test_legacy_compositor_configs_are_not_shipped(repo):
    for name in ("appearance", "autostart", "environment", "hyprland", "input",
                 "keybindings", "monitors", "windowrules"):
        assert not (repo / f"config/hypr/{name}.conf").exists()
    for name in ("colors.conf", "theme.conf"):
        assert not (repo / f"templates/hypr/{name}.j2").exists()
    assert not (repo / "provision/userlayer/hypr.conf").exists()


def test_personal_layer_supports_persistent_reduced_motion(repo):
    text = (repo / "provision/userlayer/hypr.lua").read_text()
    assert "local reduced_motion = true" in text
    assert "animations = { enabled = false }" in text
    assert "preserved by theme apply and hwe update" in text


def test_workspace_motion_is_the_shells_fog_front(repo):
    # Hyprland's workspace slide and the shell's front of fog are one gesture:
    # same 800ms, same curve — neither may drift on its own.
    template = (repo / "templates/hypr/theme.lua.j2").read_text()
    front = (repo / "config/quickshell/hwe/WsFront.qml").read_text()
    assert 'hl.curve("fog", { type = "bezier", points = { { 0.45, 0 }, { 0.2, 1 } } })' in template
    assert 'leaf = "workspaces", enabled = true, speed = 8, bezier = "fog", style = "slidefade 12%"' in template
    assert "duration: 800" in front and "[0.45, 0, 0.2, 1, 1, 1]" in front


def test_no_layer_rules_for_the_replaced_surfaces(repo):
    text = (repo / "config/hypr/windowrules.lua").read_text()
    for gone in ("waybar", "rofi", "mako", "hwe-control"):
        assert gone not in text
