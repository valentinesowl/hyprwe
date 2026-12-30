"""Accessibility constraints for shipped theme geometry and rendered UI states."""
import tomllib

import pytest

from conftest import theme_ids, theme_paths

MINIMUM_FONT_SIZES = {
    "terminal": 9.5,
    "gtk": 11,
}

SHELL = "config/quickshell/hwe"


def _theme(path):
    with open(path, "rb") as fh:
        return tomllib.load(fh)


def _qml(repo, name):
    return (repo / SHELL / name).read_text()


@pytest.mark.parametrize("theme_path", theme_paths(), ids=theme_ids())
def test_shipped_theme_has_readable_minimum_font_sizes(theme_path):
    theme = _theme(theme_path)
    for role, minimum in MINIMUM_FONT_SIZES.items():
        actual = theme.get("font", {}).get(role, minimum)
        assert actual >= minimum, f"[font].{role} is {actual}, below the {minimum} minimum"


def test_active_workspace_has_a_non_colour_marker(repo):
    # the focused workspace's pillar is taller as well as lit, never colour alone
    field = _qml(repo, "Field.qml")
    assert "+ (on ? 3 : 0)" in field


def test_the_chosen_row_has_a_non_colour_marker(repo):
    # a dot of light and a heavier weight, not only a brighter colour
    picker = _qml(repo, "Picker.qml")
    assert "opacity: row.on ? 1 : 0" in picker
    assert "font.weight: row.on ? Font.Medium : Font.Normal" in picker


def test_band_targets_span_the_whole_band(repo):
    # a 2px pillar is clicked anywhere in its slot over the band's full height
    field = _qml(repo, "Field.qml")
    assert "height: field.bandH" in field
    assert "x: -4; width: 11" in field


def test_custom_theme_accessibility_warnings_do_not_break_loading(render_theme, minimal_theme):
    minimal_theme["font"]["terminal"] = 7
    minimal_theme["sem"]["fg_dim"] = minimal_theme["sem"]["bg_normal"]
    assert render_theme.check_values(minimal_theme) == []
    warnings = render_theme.accessibility_warnings(minimal_theme)
    assert any("[font].terminal" in warning for warning in warnings)
    assert any("fg_dim" in warning for warning in warnings)
    assert render_theme.build_context(minimal_theme, lenient=False)["font"]["terminal"] == 7


def test_the_band_shows_what_the_keys_change(repo):
    """What waybar showed and the fog band keeps: the keyboard layout (and a click
    to cycle it), pending updates, sound with mute, and the keys a submap holds."""
    field, status, mode = _qml(repo, "Field.qml"), _qml(repo, "Status.qml"), _qml(repo, "Mode.qml")
    assert '"switchxkblayout", "current", "next"' in field
    assert "visible: field.layouts.length > 1" in field
    assert 'Quickshell.shellDir + "/updates.py"' in status
    assert "visible: st.updates > 0" in status
    volume = status.split("id: volIcon", 1)[1].split("\n    }", 1)[0]
    assert "acceptedButtons: Qt.LeftButton | Qt.RightButton" in volume
    assert 'if (m.button === Qt.LeftButton) Quickshell.execDetached(["pavucontrol", "--tab=3"])' in volume
    assert 'else if (m.button === Qt.RightButton) st.levels.toggleMute("vol")' in volume
    assert 'st.levels.step("vol", w.angleDelta.y > 0 ? 0.05 : -0.05)' in volume
    assert 'ev.name === "submap"' in mode
    assert '1–9 save  ·  shift 1–9 restore  ·  esc' in mode  # noqa: RUF001 — the on-screen dash


def test_theme_picker_shows_twelve_previews_without_scrolling(repo):
    # square cells, 6 per row, up to 3 rows: the whole shipped set at once
    picker = _qml(repo, "Picker.qml")
    assert 'readonly property bool square: pk.look === "themes"' in picker
    assert "Math.min(square ? 6 : 4, pk.shownItems.length)" in picker
    assert "/ view.cols), 3) * ch" in picker


def test_builtin_feedback_uses_english_and_the_shells_notifications(repo):
    checkconfig = (repo / "lib/checkconfig.sh").read_text()
    welcome = (repo / "lib/welcome.sh").read_text()
    record = (repo / "lib/record.sh").read_text()
    for text in (checkconfig, welcome, record):
        assert "hyprctl notify" not in text
        assert "notify " in text


@pytest.mark.parametrize("theme_path", theme_paths(), ids=theme_ids())
def test_shipped_moods_keep_void_geometry(theme_path, repo):
    params = _theme(theme_path)["params"]
    assert (params["rounding"], params["gaps_in"], params["gaps_out"]) == (8, 5, 8)
    assert params["atmosphere"] == theme_path.parent.name
    assert f'{params["atmosphere"]}:' in _qml(repo, "Atmosphere.js")
