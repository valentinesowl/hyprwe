# HWE themes

**English** · [Русский](README.ru.md)

A theme is **one** file: `themes/<name>/theme.toml`. From it, `hwe theme apply <name>`
renders the colors and geometry of **every** component (hyprland, the desktop shell, kitty,
GTK 3/4, Kvantum, starship, kdeglobals, hyprlock, SDDM) through the `templates/**/*.j2` templates.
No hand-duplicated palettes: you edit values in one place and everything is redrawn.

## Where themes live

Two roots, identical layout:

| Root | What it is |
|---|---|
| `themes/` (in the repo) | themes HWE ships; tracked in git |
| `~/.local/share/hwe/themes/` | **your** themes; git knows nothing about them |

Your themes live **outside the repo** on purpose: they don't show up in `git status`, don't
conflict on `git pull`, and don't disappear when you reinstall the checkout. Both roots are
visible in `hwe theme list` (yours are marked `(yours)`), and `apply`/`validate`/`pick`/`wall`
work the same with either.

A theme whose name matches a shipped one **overrides** it — that's how you retune `frost`
for yourself without touching the repo. The path to your own root is overridden with `HWE_THEMES_USER`.

## Anatomy of a theme folder

```
<root>/<name>/
├── theme.toml            # ONE source: [palette] + [sem] + [params] + [font]
├── wallpaper.png         # generated wallpaper (genwall.py) — tracked in git for shipped themes
├── wallpaper.gif         # (opt.) animated mesh wallpaper — the shell plays it
├── preview.png           # standalone theme card (genpreview.py)
└── wallpapers/           # bundled artwork for this theme
```

Only `theme.toml` is required. `wallpaper.png`/`preview.png` are generated (see below).

## `[palette]` versus `[sem]`

- **`[palette]`** is the theme's private "kitchen" (the full Catppuccin set, say). You need it
  as a reference while picking colors. Templates **never see it**.
- **`[sem]`** is the semantic **contract**: the set of roles the templates read. The code never
  reaches for raw palette names, only for roles. A missing role is a render error (fail-loud),
  not a silent black screen.

```toml
name = "My Theme"

[palette]                  # optional, for yourself
mauve = "#cba6f7"

[sem]                      # required — the contract (see the roles table)
accent = "#cba6f7"
# …

[params]                  # optional — geometry/opacity (see the table)
font = "JetBrains Mono"
```

## `[sem]` roles (required — all 19)

| Group | Roles |
|---|---|
| Surfaces (dark → light) | `bg_dark` `bg_normal` `bg_light` `bg_lighter` |
| Text (dim → contrasting) | `fg_dim` `fg_normal` `fg_bright` `fg_white` |
| Accent | `accent` `accent_soft` |
| Raw colors | `red` `green` `yellow` `orange` `blue` `magenta` `cyan` |
| Utility | `border` `urgent` |

Values are hex strings, `"#rrggbb"`. Skip any role and `hwe theme validate` and `apply` fail
with an explicit list of what's missing (you can force it with `--lenient`, and then the gaps
are filled with a screaming `#ff00ff`).

## Value shape (checked before rendering)

The contract says which keys must be there; this says what they are allowed **to be**.
Hyprland values in `config/hypr/theme.lua` are emitted through an explicit Lua serializer
(strings, booleans, numbers and arrays), so quotes, backslashes and newlines remain data.
All templates are rendered into staging first; a failure leaves the live files unchanged,
and `theme.lua` is replaced atomically. A theme is data, not code.

| What | Rule |
|---|---|
| `[sem]` roles | exactly `#rrggbb` |
| `opacity`, `active_opacity`, `inactive_opacity` | number 0…1 |
| other numeric `[params]` | number ≥ 0 (`true` won't pass for 1) |
| `scheme` | `dark` or `light` |
| `name`, `font.family` | non-empty string, no control characters and no `" ; { } \ */ /*` |
| `[font]` sizes | positive number |
| `[palette]` | free form (templates don't read it) — but no control characters |
| theme folder name | letters/digits and `. _ -`, not starting with a dot or a hyphen |

An unknown key in `[params]` is **not** an error: a theme written for a future HWE should
degrade, not crash (the templates simply don't read it). A typo in `[font]`, on the other
hand, gives a warning — there the full set of keys is known.

Themes written for hyprwe before the desktop shell still load as they are. Their Waybar and
Rofi keys (`bar_*`, `[font]` `bar`/`launcher`/`notify`, the `[ui]` table) and the rotating
border (`border_gradient`, `border_angle`, `border_animate`, `border_inactive`) are accepted
and ignored, without a warning: the band, the pickers and the border now belong to the fog
language, not to a theme.

A shape violation is **not** forgiven by `--lenient`: it fills in what a theme *forgot*, not
what it stated incorrectly.

**Auto-aliases** (you may leave them out — they're derived from the raw colors):
`good`←`green`, `warn`←`yellow`, `bad`←`red`, `info`←`blue`. Plus `transparent` = `#00000000`
is injected.

**Derived roles `on_accent` and `on_urgent`** — readable "ink" for text or a glyph drawn
**on top of** the corresponding fill (accent buttons, selected rows in Qt/GTK apps).
The renderer compares the theme's `bg_dark` and `fg_white`, with pure black/white as fallbacks
for mid-luminance fills where neither theme extreme reaches 4.5:1. You can pin either role in
`[sem]`; neither is part of the 19-role contract.

## `[params]` parameters

Every parameter has a default — you can omit all of `[params]`, and the theme renders as the base one.

| Parameter | Default | Purpose |
|---|---|---|
| `rounding` | `8` | window corner rounding |
| `border_size` | `2` | border thickness |
| `gaps_in` / `gaps_out` | `5` / `8` | inner / outer gaps |
| `opacity` | `0.94` | base opacity (terminal; focus) |
| `blur_size` / `blur_passes` | `6` / `3` | blur radius and number of passes |
| `active_opacity` / `inactive_opacity` | `opacity` / `opacity-0.04` | alpha of whole windows (a light fog: see below) |
| `scheme` | `dark` | `dark`/`light` — lightness scheme (GTK, Kvantum, kitty ANSI swaps, SDDM/hyprlock scrim) |
| `atmosphere` | `"off"` | Wallpaper lighting, reflections at the active window and the typography of titles, labels and clocks. Use a shipped theme directory name such as `void`, `neon` or `default` for Crimson. Set `anim_speed = 0` for static lighting. |
| `anim_speed` | `1.0` | speed multiplier for window animations: higher = snappier, `0` = turn everything off (workspaces keep the shell's 800ms) |
| `icon_theme` | `Adwaita` | GTK icon theme |
| `cursor_theme` | `` (empty) | cursor theme; empty = don't touch the system/Hyprland cursor |
| `gtk_theme` | `Adwaita` | GTK theme name (e.g. `adw-gtk3-dark`) |

> `opacity_unfocused` is derived from `opacity` automatically — no need to set it.

**The border comes from the fog, not from a list of colours.** Every window gets a neutral
border of `fg_dim` that dissolves downward (no frame). Windows you are not in are not dimmed:
they keep `inactive_opacity`, so a terminal beside the one you type in stays legible.

Focus light moves in Void (42 s), Garden (26 s), Ember (16 s), Amethyst (24 s),
Crimson (32 s) and Neon (21 s). The cycle carries over when focus changes. It
pauses while the picker is open or there is no visible focused window. Urgent
windows use a steady light. Other profiles keep their focus light still.

## Typography `[font]`

The `[font]` table sets the working typefaces and sizes. Sizes are in points and
`terminal` accepts fractions. The renderer fills in defaults for omitted keys.
Rust uses BlexMono and Ember uses Lilex. Both cover Latin and Russian.

`[params].atmosphere` also styles short headings, notification labels, panel and lock
clocks, and the lock-screen date. The picker gives each theme its own display title.
Menu rows, editable text and terminal output keep using `[font].family`.
Themes with `atmosphere = "off"` keep the standard mono labels and clocks.

| Key | Default | Surface |
|---|---|---|
| `family` | `JetBrains Mono` | mono font: kitty, the desktop shell, hyprlock |
| `icon_family` | `Symbols Nerd Font Mono` | standalone icon glyphs, used as a fallback after the text font |
| `fallback_family` | `JetBrains Mono` | packaged mono fallback when the theme's `family` is unavailable |
| `ui_family` | `Sans` | proportional UI font for GTK applications (size comes from `gtk`) |
| `terminal` | `9.5` | kitty (starship inherits it — it has no size of its own) |
| `gtk` | `11` | font size of GTK applications (family comes from `ui_family`) |

```toml
[font]
family   = "JetBrains Mono"
terminal = 11        # larger in the terminal
```

> Change `family` and it changes across all mono surfaces at once (kitty, the shell,
> hyprlock). GTK has a separate `ui_family` (`Sans` by default, a UI font) so the mono font
> doesn't creep into applications; the GTK size is the `gtk` key.

## Light themes (`scheme = "light"`)

The `[sem]` contract is neutral with respect to lightness: the same 19-role table, just filled
in from the light end (dark ink on light surfaces). The order of the roles doesn't change —
`bg_dark` is still the **darkest** surface (a soft gray in a light theme), and `fg_white` is
the **most contrasting** text (nearly black in a light theme).

`scheme = "light"` in `[params]` additionally switches what can't be expressed with color:

- GTK/libadwaita `prefer-dark` → off, and `gsettings color-scheme` → `prefer-light`;
- in kitty the ANSI "black"/"white" (0/7/8/15) swap ends, so that "black" text stays dark on
  light paper instead of being painted the color of the surface;

There are two shipped examples: the sharp reference **`paper`** (full brightness — it proves
the neutrality) and the soft, warm **`linen`** (low peak brightness, for a light theme in a
dark room). Kvantum selects `KvArc` for light schemes and `KvArcDark` for dark ones, with the
other installed Arc base as fallback. An explicit `HWE_KVANTUM_BASE` always wins.

Separately from `scheme`, the fog follows `bg_dark`: on `linen` and `paper` it is light, and
the shell lays it over the whole wallpaper. SDDM and hyprlock
lay an even fog of `bg_dark` over the picture, as dense as each theme needs for every word to
keep 4.5:1 over black, white and grey pictures.

All shipped themes clear **4.5:1 for meaningful small text**, including `fg_dim`, accent and
urgent roles, and **3:1 for meaningful non-text UI**. Tests cover `on_accent`/`on_urgent`,
selected states and actual alpha-composited access-screen backgrounds over white, black
and grey wallpapers. `fg_bright` retains a stricter 6:1 design target. The 3:1 large-text
threshold is never used to excuse 12px labels. Custom themes receive non-fatal accessibility
warnings instead of losing backward compatibility.

## How to add your own theme

```bash
# 1. Copy any theme as a base — into YOUR root, not the repo
mkdir -p ~/.local/share/hwe/themes
cp -r themes/mocha ~/.local/share/hwe/themes/mytheme
cd ~/.local/share/hwe/themes/mytheme
rm -f wallpaper.png preview.png    # these are mocha's images, we'll make our own now

# 2. Edit theme.toml
#    → name, [sem] roles; [palette], [params], [font], [wallpaper] are optional

# 3. Check the contract
hwe theme validate mytheme

# 4. Generate the wallpaper and preview (<repo> = your HWE checkout; needs python-numpy from pkg/dev.lst)
python3 <repo>/scripts/genwall.py    --theme theme.toml wallpaper.png
python3 <repo>/scripts/genpreview.py theme.toml preview.png

# 5. Apply
hwe theme apply mytheme          # or interactively: hwe theme pick (SUPER+SHIFT+T)
```

You don't have to edit a single template or a single config — only `theme.toml`.

> A theme without wallpapers previews on its own background colour. The full-screen
> picker uses the theme and its pictures directly.
>
> `just walls` / `just previews` regenerate the **shipped** themes (`themes/*/`) — for your own,
> call the generators directly, as above.

## Wallpapers and previews

- **`wallpaper.png`** is generated by `scripts/genwall.py` — procedural art from `[sem]` and
  the `[wallpaper]` block. 100% our own, with no third-party images or licenses — which is why
  it's tracked in git. Regenerate: `just walls` (needs `python-numpy` from `pkg/dev.lst`).

  ```toml
  [wallpaper]
  style     = "aurora"   # see the table below; "mesh" by default
  seed      = 42         # (opt.) reroll the composition without renaming the theme
  intensity = 0.65       # (opt.) accent volume, 1.0 by default
  animated  = true       # (opt.) also generate wallpaper.gif; mesh only
  ```

  For `animated = true`, `just walls` also generates a seamless 144-frame, 24fps GIF at
  1280×720 using `ffmpeg` from `pkg/dev.lst`. The desktop shell plays it under its fog while
  hyprlock/SDDM retain `wallpaper.png`.

  | style     | what it draws                             | who it suits          |
  |-----------|-------------------------------------------|-----------------------|
  | `mesh`    | soft cloudy gradient + glows              | restrained themes     |
  | `aurora`  | ribbons of light (domain-warped noise)    | organic, flowing ones |
  | `voronoi` | crystalline facets with glowing edges     | icy, low-poly ones |
  | `rust`    | brushed steel, oxidation and dark pitting   | industrial, corroded ones |
  | `grid`    | synthwave: a sun in stripes + a grid in perspective | loud, retro ones |
  | `signal`  | a barely smoldering phosphor trail in the void | near-black, empty ones |
  | `skyline` | neon night city: rooftop silhouettes + pink/cyan windows | dark, cinematic ones |

  The style is chosen **by the character of the theme**, not for the sake of variety: `neon` is
  cyberpunk, a city at night, hence `skyline`; `amethyst` is quiet everywhere except its border,
  hence the quiet `aurora`; `void` is "a barely traceable signal in the emptiness of endless
  space", hence `signal`, where the emptiness is the subject. The composition (gradient angle,
  the number and positions of the glows, the cell count)
  is derived from seed = crc32 of the theme name — each theme gets its own picture, not a shared
  one in a different shade. `intensity` is for dark themes with a bright accent: `void` has a
  `#050508` background against a `#00ffd2` accent, and at full volume the wallpaper shouts over
  the desktop.
- **`preview.png`** is a standalone card with the theme name, palette and geometric
  motif. Run `just previews` to regenerate the cards with `scripts/genpreview.py`.
  The README gallery uses screenshots from [assets/screenshots](../assets/screenshots/).
  Run `just gallery` to rebuild it.
- Each shipped theme includes [three wallpapers](../assets/wallpaper-previews/README.md)
  in `themes/<name>/wallpapers/`. Git ignores extra files in these directories.
- Keep personal photos and GIFs in `~/.config/hwe/themes/<name>/wallpapers/`.
  Both pickers show them alongside the bundled artwork. The file `.current_wallpaper`
  in this personal directory remembers your choice.

## How it works under the hood

`scripts/render-theme.py` reads `theme.toml`, checks the `[sem]` contract, then walks all of
`templates/**/*.j2` and renders each into `config/…` (Jinja2, `StrictUndefined` — touching an
undefined variable is an error). There are filters for the different syntaxes: `noh`
(`#cba6f7`→`cba6f7`), `rgb`/`rgba` (Hyprland), `kcol` (`203,166,247` for KDE), and Jinja's
own `tojson` for the shell's `theme.json`. After that,
`hwe theme apply` symlinks the result into `~/.config` and reloads the running applications.
