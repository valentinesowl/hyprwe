"""Static and contrast checks for SDDM and hyprlock access screens."""
import tomllib

import pytest
from test_theme_contrast import TEXT_MIN, composite, contrast_ratio

from conftest import theme_ids, theme_paths


def test_sddm_uses_the_lock_screens_even_fog(repo):
    """The greeter and the lock are one screen: the same per-theme fog, no slab."""
    template = (repo / "templates/sddm/theme.conf.j2").read_text()
    qml = (repo / "provision/sddm/hwe/Main.qml").read_text()
    assert 'ScrimColor="{{ sem.bg_dark }}"' in template
    assert 'ScrimOpacity="{{ lock_fog_opacity }}"' in template
    assert "color: cScrim" in qml
    assert 'color: "#000000"; opacity:' not in qml


def test_sddm_words_use_only_the_checked_roles(repo):
    """Text is fg_bright / fg_white only; urgent is a dot of light, never ink."""
    template = (repo / "templates/sddm/theme.conf.j2").read_text()
    assert "fg_dim" not in template
    assert 'FgColor="{{ sem.fg_bright }}"' in template
    assert 'FgWhite="{{ sem.fg_white }}"' in template
    qml = (repo / "provision/sddm/hwe/Main.qml").read_text()
    assert "color: cErr" in qml
    assert all("radius" in line for line in qml.splitlines() if "color: cErr" in line)


def test_sddm_exposes_keyboard_state_and_focus(repo):
    qml = (repo / "provision/sddm/hwe/Main.qml").read_text()
    assert "keyboard.capsLock" in qml
    assert "keyboard.currentLayout" in qml
    assert "activeFocusOnTab: true" in qml
    assert "KeyNavigation.down: loginButton" in qml
    assert "Keys.onReturnPressed: act.activated()" in qml       # every act word
    assert "onActivated: root.doLogin()" in qml                 # Enter on LOG IN logs in
    assert "onAccepted: root.doLogin()" in qml                  # Enter in the password
    assert "root.showPassword ? TextInput.Normal : TextInput.Password" in qml


HYPRLOCK_TEXT = ["fg_bright", "fg_white"]   # every word on the lock is one of these


def test_hyprlock_has_an_even_fog_and_caps_lock_feedback(repo):
    template = (repo / "templates/hypr/hyprlock.conf.j2").read_text()
    assert "size = 100%, 100%" in template
    assert "color = {{ sem.bg_dark|rgba(lock_fog) }}" in template
    assert "lockstate.py" in template
    assert "grace" not in template


def test_hyprlock_words_use_only_the_checked_roles(repo):
    """fg_dim and urgent never colour text on the lock: urgent is a dot of light only."""
    template = (repo / "templates/hypr/hyprlock.conf.j2").read_text()
    body = "\n".join(line for line in template.splitlines() if not line.lstrip().startswith("#"))
    assert "fg_dim" not in body
    assert body.count("sem.urgent") == 1 and "●" in body


@pytest.mark.parametrize("theme_path", theme_paths(), ids=theme_ids())
@pytest.mark.parametrize("wallpaper", ["#000000", "#ffffff", "#808080"])
@pytest.mark.parametrize("role", HYPRLOCK_TEXT)
def test_hyprlock_text_survives_the_fog(render_theme, theme_path, wallpaper, role):
    with open(theme_path, "rb") as handle:
        sem = tomllib.load(handle)["sem"]
    fog = int(render_theme.lock_fog(sem), 16)
    background = composite(sem["bg_dark"], wallpaper, fog / 255)
    ratio = contrast_ratio(sem[role], background)
    assert ratio >= TEXT_MIN, f"{role} on the lock's fog is {ratio:.2f}:1 over {wallpaper}"


@pytest.mark.parametrize("theme_path", theme_paths(), ids=theme_ids())
def test_hyprlock_fog_lets_the_picture_through(render_theme, theme_path):
    """The fog is as dense as the words need, never a slab: every shipped theme stays
    below opaque (a theme needing ff would mean its text roles are the problem)."""
    with open(theme_path, "rb") as handle:
        sem = tomllib.load(handle)["sem"]
    assert int(render_theme.lock_fog(sem), 16) <= 0xD0


@pytest.mark.parametrize("theme_path", theme_paths(), ids=theme_ids())
def test_sddm_opacity_is_the_lock_fog(render_theme, theme_path):
    with open(theme_path, "rb") as handle:
        sem = tomllib.load(handle)["sem"]
    ctx = render_theme.build_context({"name": "t", "sem": sem}, lenient=True)
    assert ctx["lock_fog_opacity"] == f"{int(render_theme.lock_fog(sem), 16) / 255:.3f}"
