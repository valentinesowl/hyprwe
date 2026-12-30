#!/usr/bin/env python3
"""render-theme.py — HWE theme generator.

Reads ONE source of truth (themes/<name>/theme.toml: semantic palette + params)
and renders every component's colour file from Jinja2 templates, so colours are
authored once and all configs regenerate.

Usage:
    render-theme.py <theme.toml> <templates_dir> <out_dir> [--check]

  --check   validate the theme against the role contract and exit (render nothing)

Templates read semantic ROLES, never a theme's private palette; a missing role
fails loud (clear error, non-zero). Values are shape-checked before anything is
rendered — see check_values().
"""
from __future__ import annotations

import math
import os
import re
import shutil
import sys
import tempfile
import tomllib
from pathlib import Path
from typing import TYPE_CHECKING

# jinja2 is imported lazily (inside make_env) rather than here so the value-shape
# validators below — check_values/validate — can be imported on a box without
# python-jinja. The maintainer tools (genwall.py, genpreview.py) reuse them to
# hold a stranger's theme to the SAME safety line as the runtime renderer,
# without dragging in a dependency they don't otherwise need. The type-checking
# import keeps the make_env return annotation meaningful without importing at run.
if TYPE_CHECKING:
    from jinja2 import Environment

# ── The role contract every theme must satisfy ────────────────────────────
REQUIRED_ROLES = [
    # surfaces (dark -> light)
    "bg_dark", "bg_normal", "bg_light", "bg_lighter",
    # text (dim -> max contrast)
    "fg_dim", "fg_normal", "fg_bright", "fg_white",
    # accent
    "accent", "accent_soft",
    # raw colours (widget multicolour)
    "red", "green", "yellow", "orange", "blue", "magenta", "cyan",
    # service
    "border", "urgent",
]
# Semantic aliases derived from raw colours if a theme doesn't set them.
ALIASES = {"good": "green", "warn": "yellow", "bad": "red", "info": "blue"}

UGLY = "#ff00ff"  # loud placeholder so a forgotten role screams on screen

# ── Typography contract ───────────────────────────────────────────────────
# Font family + per-surface sizes are a first-class part of a theme (table
# [font] in theme.toml), parallel to the [sem] colour contract. These are the
# nice defaults (== the current look) that fill in for any key a theme omits —
# so a theme can tune one surface without redeclaring the rest. Every shipped
# theme still declares the whole block for discoverability.
FONT_DEFAULTS = {
    # The mono font a theme is written in (terminal, the desktop shell, lock).
    # A PLAIN family on purpose: the icon glyphs come from icon_family below,
    # not from a patched copy of this one.
    "family":    "JetBrains Mono",
    # Where the shell's and the prompt's icons come from. Splitting it out of
    # `family` is what lets a theme choose its typeface freely: any font can be
    # the text font, because none of them has to carry the icons as well. It
    # also shrinks what has to be trusted — one small glyph font instead of a
    # patched build of every family — and every surface below declares it as a
    # fallback, so a missing glyph resolves here instead of rendering as tofu.
    "icon_family": "Symbols Nerd Font Mono",
    # What to fall back to when `family` is not installed. Every surface names it
    # between the theme's font and the icons, so a theme whose typeface is not
    # packaged on this distribution degrades to a good mono rather than to
    # whatever the system happens to pick. JetBrains Mono because it is packaged
    # everywhere HWE runs — that is the whole requirement for this slot.
    "fallback_family": "JetBrains Mono",
    "ui_family": "Sans",  # the UI/proportional font for GTK apps (size from [font].gtk)
    "terminal":  9.5,   # kitty
    "gtk":       11,    # GTK apps (proportional; family is ui_family, this is the size)
}
FONT_ROLES = list(FONT_DEFAULTS)
# Sizes of surfaces the desktop shell replaced (waybar, rofi, mako). The
# shell's type scale is part of its language, not a theme's. Themes written for an
# older HWE still carry them: accepted and ignored, without a warning per apply.
RETIRED_FONT_KEYS = ("bar", "launcher", "notify")
# The two [font] keys that are FAMILIES (strings), not point sizes.
FONT_FAMILY_KEYS = ("family", "icon_family", "fallback_family", "ui_family")

# ── Value shapes ──────────────────────────────────────────────────────────
# The role contract says WHICH keys a theme must set; this says what a value is
# allowed to BE. Config-specific serializers keep values inert: Hyprland's Lua
# strings escape quotes, backslashes and control characters, while the other
# formats retain their own strict shape checks. A theme is data, not code.
#
# Each checker returns None when the value is fine, else the complaint.
HEX_RE = re.compile(r"#[0-9a-fA-F]{6}")


def _renderable(value):
    """Anything written into a config file: no control characters."""
    if isinstance(value, str) and any(ord(ch) < 0x20 or ord(ch) == 0x7F for ch in value):
        return "must not contain control characters (a newline injects config directives)"
    return None


def _text(value):
    """A non-empty single-line string (a font family, a theme's name)."""
    if not isinstance(value, str):
        return "must be a string"
    if not value.strip():
        return "must not be empty"
    return _renderable(value)


# A value that lands in a config file's HEADER COMMENT (a theme's `name`) or in a
# QUOTED value (a font family) needs more than "no control characters". Colours
# and numbers are already inert everywhere — they match a fixed shape. These two
# are free-form strings, and the files they reach are not all forgiving: gtk/qt
# .css uses `/* … */` block comments and double-quoted values,
# so `*/` (or `/*`) ends a comment and `"` ends a value, after which the rest is
# read as live config. (Hyprland/kitty comment to end-of-line, so a newline — the
# one sequence that could inject an `exec-once` — is what matters there, and
# _renderable already bars it.) `;{}\` are structural in CSS too. Barring the
# set below is what keeps "a theme from a stranger is safe to render" true for
# every file, not just for the compositor.
_UNSAFE_INLINE = ('"', ";", "{", "}", "\\", "*/", "/*")


def _inline(value):
    """A non-empty single-line string that stays inert wherever it is interpolated."""
    problem = _text(value)
    if problem:
        return problem
    for bad in _UNSAFE_INLINE:
        if bad in value:
            return f"must not contain {bad!r} (it would break out of a comment or a quoted value)"
    return None


def _colour(value):
    if not isinstance(value, str) or not HEX_RE.fullmatch(value):
        return "must be a #rrggbb colour"
    return None


def _number(low=None, high=None):
    def check(value):
        # bool is an int in Python — `blur_size = true` must not read as 1.
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            return "must be a number"
        # TOML has literal inf/nan. They pass the bound checks (nan compares
        # False both ways; inf slips any unbounded param) and then either crash
        # the renderer on arithmetic or render the token 'inf' into a config —
        # a malicious theme turned into a desktop DoS.
        if isinstance(value, float) and not math.isfinite(value):
            return "must be a finite number"
        if low is not None and value < low:
            return f"must be >= {low}"
        if high is not None and value > high:
            return f"must be <= {high}"
        return None

    return check


def _one_of(allowed):
    def check(value):
        if value not in allowed:
            return f"must be one of: {', '.join(allowed)}"
        return None

    return check


def _typography(face, size, weight, spacing, clock_weight, clock_spacing, *, caps=False, italic=False):
    """Short headings and digits, shared by Quickshell and hyprlock.

    Spacing is in pixels at the reference size (21 px for the clock).
    A missing face follows the theme's own mono. Keep family names out of commands.
    """
    return {
        "heading": {"family": face, "size": size, "weight": weight, "spacing": spacing,
                    "caps": caps, "italic": italic},
        "clock": {"weight": clock_weight, "spacing": clock_spacing},
    }


TYPOGRAPHY = {
    "void":     _typography("Noto Sans",                15, 300, 3.8, 300,  2,   caps=True),
    "neon":     _typography("Noto Sans ExtraCondensed", 24, 900, 0.8, 800, -0.5, caps=True, italic=True),
    "garden":   _typography("Noto Serif",               22, 400, 0,   400,  0,   italic=True),
    "frost":    _typography(None,                       16, 500, 2,   500,  1,   caps=True),
    "mono":     _typography(None,                       21, 700, -0.4, 700,  0.1),
    "rust":     _typography("Noto Sans Condensed",      21, 900, 1.3, 700,  1,   caps=True),
    "ember":    _typography("Liberation Serif",         25, 400, 0,   400,  0),
    "default":  _typography("Noto Serif",               18, 700, 0.6, 600,  0.5, caps=True),
    "amethyst": _typography("Liberation Serif",         17, 400, 2,   300,  0.5, caps=True),
    "mocha":    _typography("Noto Sans",                20, 600, -0.5, 500,  0),
    "paper":    _typography("Liberation Serif",         24, 700, -0.4, 500,  0),
    "linen":    _typography(None,                       19, 400, -0.5, 400,  0,   italic=True),
}

# [params]. Unknown keys are deliberately absent from the check: a theme written
# for a newer HWE must degrade quietly, not explode. Templates use
# StrictUndefined, so a key nothing reads is simply never rendered.
ATMOSPHERES = ("off", *TYPOGRAPHY)
PARAM_SPEC = {
    "atmosphere":       _one_of(ATMOSPHERES),
    "rounding":         _number(0),
    "border_size":      _number(0),
    "gaps_in":          _number(0),
    "gaps_out":         _number(0),
    "blur_size":        _number(0),
    "blur_passes":      _number(0),
    "opacity":          _number(0, 1),
    "active_opacity":   _number(0, 1),
    "inactive_opacity": _number(0, 1),
    "anim_speed":       _number(0),     # window-animation speed multiplier; 0 = off
    "scheme":           _one_of(("dark", "light")),  # light/dark preference (GTK, KDE)
    "icon_theme":       _inline,
    "cursor_theme":     _inline,
    "gtk_theme":        _inline,
    "font":             _inline,  # legacy family alias; [font].family supersedes it
}

# [font]: sizes are points (px for the bar). No upper bound — an absurd size is
# the author's business; a negative one is a bug.
FONT_SPEC = {
    **{key: _inline for key in FONT_FAMILY_KEYS},
    **{key: _number(0.1) for key in FONT_DEFAULTS if key not in FONT_FAMILY_KEYS},
}

def check_values(theme: dict) -> list[str]:
    """Return every malformed value in the theme ([] means all shapes are sound).

    Separate from validate(): a missing role is an incomplete theme (--lenient
    may force it through with the placeholder), while a malformed value is not
    theme data at all and is never rendered.
    """
    errors: list[str] = []

    def check(label, value, checker):
        problem = checker(value)
        if problem:
            # !r keeps a smuggled newline from breaking the error across lines.
            errors.append(f"{label} {problem} (got {value!r})")

    check("name", theme.get("name"), _inline)

    for role, value in sorted(theme.get("sem", {}).items()):
        # An absent role is validate()'s to report — don't say it twice.
        if value == "" or value is None:
            continue
        check(f"sem.{role}", value, _colour)

    for key, value in sorted(theme.get("params", {}).items()):
        if key in PARAM_SPEC:
            check(f"params.{key}", value, PARAM_SPEC[key])

    for key, value in sorted(theme.get("font", {}).items()):
        if key in FONT_SPEC:
            check(f"font.{key}", value, FONT_SPEC[key])

    # [palette] is the theme's private workbench — free-form by design and read
    # by no template. It still reaches the render context, so hold it to the one
    # rule that is about safety rather than shape.
    for key, value in sorted(theme.get("palette", {}).items()):
        check(f"palette.{key}", value, _renderable)

    return errors


def load_theme(path: Path) -> dict:
    with path.open("rb") as fh:
        data = tomllib.load(fh)
    data.setdefault("name", path.parent.name)
    data.setdefault("sem", {})
    data.setdefault("params", {})
    data.setdefault("font", {})
    return data


def validate(theme: dict) -> list[str]:
    """Return the list of missing roles ([] means the contract is satisfied)."""
    sem = theme.get("sem", {})
    missing = [r for r in REQUIRED_ROLES if not sem.get(r)]
    return missing


def _relative_luminance(hex_colour: str) -> float:
    """WCAG relative luminance of an #rrggbb colour (0.0 black .. 1.0 white).

    Used only to pick a legible ink for text drawn ON the accent (on_accent) —
    the same maths the contrast tests use, kept dependency-free here."""
    h = hex_colour.lstrip("#")
    try:
        channels = [int(h[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    except (ValueError, IndexError):
        return 0.0

    def linear(c: float) -> float:
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = (linear(c) for c in channels)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def _contrast(a: str, b: str) -> float:
    la, lb = _relative_luminance(a), _relative_luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


LOCK_TEXT_ROLES = ("fg_bright", "fg_white")   # every word hyprlock draws
LOCK_TEXT_MIN = 4.5


def _composite(fg: str, bg: str, alpha: float) -> str:
    f, b = fg.lstrip("#"), bg.lstrip("#")
    return "#" + "".join(
        f"{round(int(f[i:i + 2], 16) * alpha + int(b[i:i + 2], 16) * (1 - alpha)):02x}"
        for i in (0, 2, 4)
    )


def lock_fog(sem: dict) -> str:
    """The lock screen's even fog (bg_dark alpha, two hex digits): the least that keeps
    every word at 4.5:1 over a black, a white and a grey picture — as much fog as the
    words need, no more. Falls back to opaque when nothing less works."""
    try:
        for alpha in range(0x80, 0x100):
            if all(
                _contrast(sem[role], _composite(sem["bg_dark"], wall, alpha / 255)) >= LOCK_TEXT_MIN
                for role in LOCK_TEXT_ROLES
                for wall in ("#000000", "#ffffff", "#808080")
            ):
                return f"{alpha:02x}"
    except (KeyError, ValueError):
        pass
    return "ff"


def fog_is_dark(bg_dark: str) -> bool:
    """Is the theme's fog (bg_dark) dark — is black the nearer extreme? Then
    Hyprland's black dim reads as the fog itself. The contrast midpoint between
    black and white sits at relative luminance 0.179. Shipped: 10 of 12 themes
    are dark; linen and paper are light (LANGUAGE.md §8.5)."""
    if not HEX_RE.fullmatch(str(bg_dark)):
        return True
    return _relative_luminance(bg_dark) < 0.179


def accessibility_warnings(theme: dict) -> list[str]:
    """Non-fatal guidance for custom themes; shipped themes are held to these in pytest."""
    warnings = []
    minimums = {"terminal": 9.5, "gtk": 11}
    for role, minimum in minimums.items():
        value = theme.get("font", {}).get(role, FONT_DEFAULTS[role])
        if isinstance(value, (int, float)) and not isinstance(value, bool) and value < minimum:
            warnings.append(f"[font].{role}={value} is below the accessible minimum {minimum}")
    sem = theme.get("sem", {})
    surface = sem.get("bg_normal")
    if surface:
        for role in ("fg_normal", "fg_dim", "red", "urgent"):
            colour = sem.get(role)
            if colour and _contrast(colour, surface) < 4.5:
                warnings.append(f"[sem].{role} on bg_normal is below 4.5:1")
    if sem.get("accent") and sem.get("bg_dark") and _contrast(sem["accent"], sem["bg_dark"]) < 4.5:
        warnings.append("[sem].accent on bg_dark is below 4.5:1")
    return warnings


def _pick_on_accent(accent: str, bg_dark: str, fg_white: str) -> str:
    """Pick the strongest ink for a filled semantic colour.

    Theme extremes come first so ordinary selections retain the palette's character.
    Pure black and white are fallbacks for mid-luminance fills where neither themed
    extreme reaches the 4.5:1 small-text floor (notably urgent rows in light themes).
    """
    candidates = (bg_dark, fg_white, "#000000", "#ffffff")
    return max(candidates, key=lambda ink: _contrast(accent, ink))


def build_context(theme: dict, *, lenient: bool) -> dict:
    sem = dict(theme.get("sem", {}))
    for role in REQUIRED_ROLES:
        if not sem.get(role):
            sem[role] = UGLY if lenient else sem.get(role)
    # fill aliases from raw colours unless the theme set them explicitly
    for alias, source in ALIASES.items():
        sem.setdefault(alias, sem.get(source, UGLY))
    sem["transparent"] = "#00000000"

    # on_accent: legible ink for text/glyphs painted ON an accent fill (the pill
    # workspace chip, accent buttons). Auto-derived from the accent's luminance
    # so a theme never has to think about it, but a theme MAY pin it in [sem].
    # Not a REQUIRED role: every existing theme renders unchanged.
    sem.setdefault(
        "on_accent",
        _pick_on_accent(sem.get("accent", UGLY), sem.get("bg_dark", UGLY), sem.get("fg_white", UGLY)),
    )
    sem.setdefault(
        "on_urgent",
        _pick_on_accent(sem.get("urgent", UGLY), sem.get("bg_dark", UGLY), sem.get("fg_white", UGLY)),
    )

    # Typography contract: [font] merged over the nice defaults (the fallback).
    # Unknown keys are almost always typos — surface them loudly, don't swallow.
    font = dict(FONT_DEFAULTS)
    for key, val in theme.get("font", {}).items():
        if key in RETIRED_FONT_KEYS:
            continue
        if key not in FONT_DEFAULTS:
            sys.stderr.write(f"[theme] warning: unknown [font] key '{key}' (ignored)\n")
            continue
        font[key] = val

    params = dict(theme.get("params", {}))
    # Back-compat alias: a few templates historically read params.font (family).
    params["font"] = font["family"]

    # Translucency, per-theme; defaults preserve historic HWE values. `opacity` is
    # base terminal (kitty) alpha; active/inactive apply to whole windows.
    params.setdefault("opacity", 0.94)
    # Derived so a theme tunes one knob (0.94 -> 0.90).
    params["opacity_unfocused"] = round(float(params["opacity"]) - 0.04, 4)
    # Default active/inactive to opacity so EVERY window (not just terminals) shows
    # blur through. A theme may pin them (void: active == inactive). Applied via a
    # global windowrule in hypr/theme.lua whose 3rd value forces fullscreen opaque.
    params.setdefault("active_opacity", params["opacity"])
    params.setdefault("inactive_opacity", params["opacity_unfocused"])

    # Window geometry, rendered into hypr/theme.lua (required after and overriding
    # appearance.lua). Defaults mirror that baseline so omitting them renders
    # unchanged and StrictUndefined never trips on a missing key.
    params.setdefault("border_size", 2)
    params.setdefault("rounding", 8)
    params.setdefault("gaps_in", 5)
    params.setdefault("gaps_out", 8)

    # Two independent knobs: blur_size = kernel radius per pass (strength),
    # blur_passes = passes stacked (quality, costlier). Drive window blur (theme.lua)
    # and the hyprlock background; defaults mirror appearance.lua.
    params.setdefault("blur_size", 6)
    params.setdefault("blur_passes", 3)

    # Desktop look-and-feel knobs that used to be hardcoded outside the theme:
    #   scheme        — light/dark preference handed to GTK (prefer-dark) and KDE.
    #   anim_speed    — a single multiplier over the window-animation durations in
    #                   the generated theme.lua; 1.0 = the historic feel, higher =
    #                   snappier, 0 = animations off. A quiet theme can slow down.
    #   *_theme       — icon / cursor / GTK theme names, previously pinned to
    #                   Adwaita in the templates. Defaults keep the current look.
    params.setdefault("scheme", "dark")
    params.setdefault("anim_speed", 1.0)
    params.setdefault("icon_theme", "Adwaita")
    params.setdefault("cursor_theme", "")   # "" = leave the system/Hyprland cursor
    params.setdefault("gtk_theme", "Adwaita")
    # Convenience flags for templates (StrictUndefined-friendly booleans).
    params["is_light"] = params["scheme"] == "light"
    params["prefer_dark"] = 0 if params["is_light"] else 1

    # Window-animation durations (deciseconds, one decimal kept), scaled by anim_speed.
    # The fog's timing, tuned live: a window condenses in 550ms and dissolves in 380ms;
    # its neighbours make room in 350ms — faster than it appears, or the new window
    # lands on the old one. anim_speed is a "faster" knob (higher = shorter =
    # snappier), and 0 turns animations off entirely (params.anim = None → the
    # template disables the animation group). Clamped to >= 1ds because Hyprland
    # rejects a zero-duration animation.
    # (Workspaces are not scaled: their 800ms belong to the shell's front of fog.)
    _anim_base = {"windows": 5.5, "windowsIn": 5.5, "windowsOut": 3.8,
                  "windowsMove": 3.5, "border": 8, "fade": 6}
    _speed = float(params["anim_speed"])
    params["anim"] = (
        {name: max(1, round(base / _speed, 1)) for name, base in _anim_base.items()}
        if _speed > 0 else None
    )

    # Absolute path to the repo's scripts/ so generated configs (hyprlock's lock
    # state line) can reference helper scripts wherever HWE lives.
    scripts_dir = str(Path(__file__).resolve().parent)
    # The access screens' even fog (hyprlock alpha hex; SDDM opacity): see lock_fog().
    fog = lock_fog(sem)
    # Whether the fog is dark (the shell's theme.json: a light fog is laid over the
    # whole picture). Inactive windows are never veiled — they keep the theme's own
    # inactive_opacity, so a terminal you are not in stays legible.
    dark = fog_is_dark(sem.get("bg_dark", UGLY))

    # [palette] is the theme's private workbench and no template reads it, so it
    # is deliberately NOT put in the render context: injecting a free-form,
    # loosely-checked value that nothing uses only widens the surface. A future
    # template that wants it will fail loudly on StrictUndefined — the signal to
    # add it here AND tighten its check — rather than smuggle syntax silently.
    return {"name": theme["name"], "sem": sem, "params": params, "font": font,
            "typography": TYPOGRAPHY.get(params.get("atmosphere")),
            "scripts_dir": scripts_dir, "lock_fog": fog, "fog_dark": dark,
            "lock_fog_opacity": f"{int(fog, 16) / 255:.3f}"}


# ── Jinja filters for the various config colour syntaxes ───────────────────
def _noh(c: str) -> str:
    """'#cba6f7' -> 'cba6f7' (Hyprland rgb(), kitty, etc.)."""
    return str(c).lstrip("#")


def _rgb(c: str) -> str:
    """'#cba6f7' -> 'rgb(cba6f7)' (Hyprland)."""
    return f"rgb({_noh(c)})"


def _rgba(c: str, alpha: str = "ff") -> str:
    """'#cba6f7' -> 'rgba(cba6f7ff)' (Hyprland, alpha as 2 hex digits)."""
    return f"rgba({_noh(c)}{alpha})"


def _kcol(c: str) -> str:
    """'#cba6f7' -> '203,166,247' (KDE kdeglobals / KColorScheme r,g,b)."""
    h = _noh(c)
    return f"{int(h[0:2], 16)},{int(h[2:4], 16)},{int(h[4:6], 16)}"


def _lua(value) -> str:
    """Serialize theme data as Lua, never as interpolated source code."""
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        if isinstance(value, float) and not math.isfinite(value):
            raise ValueError("Lua numbers must be finite")
        return repr(value)
    if isinstance(value, str):
        escapes = {"\\": "\\\\", '"': '\\"', "\n": "\\n", "\r": "\\r",
                   "\t": "\\t", "\b": "\\b", "\f": "\\f"}
        body = "".join(escapes.get(ch, f"\\{ord(ch):03d}" if ord(ch) < 32 or ord(ch) == 127 else ch)
                       for ch in value)
        return f'"{body}"'
    if isinstance(value, (list, tuple)):
        return "{ " + ", ".join(_lua(item) for item in value) + " }"
    if isinstance(value, dict):
        return "{ " + ", ".join(f"[{_lua(str(key))}] = {_lua(item)}" for key, item in value.items()) + " }"
    raise TypeError(f"cannot serialize {type(value).__name__} as Lua")


def make_env(templates_dir: Path) -> Environment:
    try:
        from jinja2 import Environment, FileSystemLoader, StrictUndefined
    except ModuleNotFoundError:
        sys.exit("render-theme: missing dependency 'python-jinja' (pacman -S python-jinja)")
    env = Environment(
        loader=FileSystemLoader(str(templates_dir)),
        undefined=StrictUndefined,       # referencing an undefined var is an error
        keep_trailing_newline=True,
        autoescape=False,
    )
    env.filters["noh"] = _noh
    env.filters["rgb"] = _rgb
    env.filters["rgba"] = _rgba
    env.filters["kcol"] = _kcol
    env.filters["lua"] = _lua
    return env


def _atomic_write(dest: Path, rendered: str) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=f".{dest.name}.", dir=dest.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(rendered)
        os.replace(temporary, dest)
    except BaseException:
        os.unlink(temporary)
        raise


def render_all(theme: dict, templates_dir: Path, out_dir: Path, *, lenient: bool) -> list[Path]:
    ctx = build_context(theme, lenient=lenient)
    env = make_env(templates_dir)
    out_dir.parent.mkdir(parents=True, exist_ok=True)
    staging = Path(tempfile.mkdtemp(prefix=f".{out_dir.name}.stage-", dir=out_dir.parent))
    try:
        staged = []
        for tmpl_path in sorted(templates_dir.rglob("*.j2")):
            rel = tmpl_path.relative_to(templates_dir).with_suffix("")
            dest = staging / rel
            dest.parent.mkdir(parents=True, exist_ok=True)
            rendered = env.get_template(str(tmpl_path.relative_to(templates_dir))).render(**ctx)
            dest.write_text(rendered, encoding="utf-8")
            staged.append((rel, rendered))
        written = []
        for rel, rendered in staged:
            dest = out_dir / rel
            _atomic_write(dest, rendered)
            written.append(dest)
        # Only a complete successful render may remove pre-Lua generated output.
        for legacy in ("colors.conf", "theme.conf"):
            (out_dir / "hypr" / legacy).unlink(missing_ok=True)
        return written
    finally:
        shutil.rmtree(staging)


def main(argv: list[str]) -> int:
    args = [a for a in argv if not a.startswith("--")]
    check_only = "--check" in argv
    lenient = "--lenient" in argv
    if len(args) < 1:
        sys.exit(__doc__)

    theme_path = Path(args[0])
    theme = load_theme(theme_path)

    # Shape first: a malformed value is not theme data, so --lenient does not
    # forgive it and nothing gets rendered from it. Label by directory — the
    # theme's own `name` is one of the things in question here.
    label = theme_path.parent.name
    problems = check_values(theme)
    if problems:
        for problem in problems:
            sys.stderr.write(f"[theme] '{label}': {problem}\n")
        sys.stderr.write(
            f"[theme] refusing to render '{label}': a theme is data, and the value(s) "
            "above are not valid theme data\n"
        )
        return 2

    missing = validate(theme)
    if missing:
        sys.stderr.write(
            f"[theme] '{theme['name']}' is missing {len(missing)} role(s): "
            f"{', '.join(missing)}\n"
        )
        if not lenient:
            sys.stderr.write("[theme] refusing to render an incomplete theme (use --lenient to force)\n")
            return 2
    for warning in accessibility_warnings(theme):
        sys.stderr.write(f"[theme] '{label}': accessibility warning: {warning}\n")
    if check_only:
        if not missing:
            print(f"[theme] '{theme['name']}' satisfies the contract ({len(REQUIRED_ROLES)} roles)")
        return 2 if missing else 0

    templates_dir = Path(args[1])
    out_dir = Path(args[2])
    written = render_all(theme, templates_dir, out_dir, lenient=lenient)
    for p in written:
        print(f"[theme] rendered {p}")
    print(f"[theme] applied '{theme['name']}' -> {len(written)} file(s)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
