# Customization and Hyprland configuration

**English** · [Русский](CUSTOMIZATION.ru.md) · [Back to the project](../README.md)

## Your own settings

Some things cannot come from the repository, because they are not the same twice: your
displays, the keys your hands already know, the packages this particular machine needs.
Those live in `~/.config/hwe/` — **outside the checkout**, created for you on install and
never rewritten afterwards.

| File | What it holds |
|---|---|
| `hypr.lua` | displays, input, keybinds — required **last**, so it overrides what hyprwe ships |
| `packages.lst` | extra packages for this machine (the distribution's own) |
| `packages-aur.lst` | the same, from the AUR (Arch; skipped on Ubuntu) |
| `hyprsunset.conf` | your night-light schedule — `hwe sunset` toggles it |
| `kanshi.conf` | your monitor profiles — dock and the layout follows, undock and it snaps back |
| `themes/` | hyprwe's own notes per theme — which theme is applied, which wallpaper each one uses |

```bash
$EDITOR ~/.config/hwe/hypr.lua    # your monitors go here, not in config/hypr/monitors.lua
hyprctl reload                     # SUPER+SHIFT+R
```

For reduced motion, uncomment `local reduced_motion = true` in that file and reload
Hyprland. The personal block disables window and workspace animations and blur; the setting
survives updates. The desktop shell's own motion — the light along the band, the fog that
gathers around a window — is not reduced by it yet.

For a laptop that meets a dock, `kanshi.conf` is the better home for the monitors: a
profile applies the moment its outputs are all connected. Use one owner per output — a
display managed by kanshi should not also have an `hl.monitor` call in `hypr.lua`.

**Upgrading from hyprwe 1.4:** an untouched legacy `hypr.conf` gains a new `hypr.lua`
automatically. If you changed `hypr.conf`, `hwe update` stops before deployment until you
create `hypr.lua` yourself. The old file is preserved for reference and is never executed
or deleted by hyprwe. See the skeleton for `hl.monitor`, `hl.config`, `hl.bind` and
`hyprland.start` examples. The other Hypr* tools still use their `.conf` files.

The location is the whole point. `config/` is deployed as symlinks into the repository, so
tuning something in place would be an edit to a **tracked file** — and `hwe update` refuses
to pull onto a dirty tree. Kept in `~/.config/hwe/` instead, `git status` stays clean whatever
you change, a pull can never conflict with your setup, and replacing the checkout does not
take your settings with it.

A theme of your own goes in `~/.local/share/hwe/themes/<name>/`, where it shadows a shipped
theme of the same name. See [Writing a theme](../themes/README.md).

`hwe doctor` states what you have made your own and never calls it drift. The one thing it
does report is a **missing** file — `hwe update` puts it back. A file you have edited is
never rewritten; one you have *not* quietly keeps up with the shipped defaults. To restore
the defaults, `hwe update --reset-defaults` keeps your versions beside them as `*.hwe-bak`.

## The Hyprland config

The entry point is `config/hypr/hyprland.lua`, which requires each module separately:

| File | What it covers |
|---|---|
| `environment.lua` | session environment variables |
| `monitors.lua` | the fallback output rule (**yours** go in `~/.config/hwe/hypr.lua`) |
| `appearance.lua` | general / decoration / blur / curves / animations |
| `theme.lua` | **generated** — the fog's border, geometry, opacity, animations |
| `input.lua` | keyboard (us/ru), touchpad, gestures |
| `keybindings.lua` | described keybinds |
| `windowrules.lua` | window rules, games among them |
| `session-layout.lua` | Lua layout provider for exact session restore |
| `autostart.lua` | one `hyprland.start` handler for session programs, the desktop shell among them |

Last of all, `~/.config/hwe/hypr.lua` overrides everything above it. `hypridle.conf` handles
idle → lock/DPMS, and `hyprlock.conf` is generated. On every login `hwe checkconfig --notify`
puts syntax errors on screen, should Hyprland change its grammar.

### Games

Proton games, Wine programs and gamescope are recognised by window class, with nothing to
turn on. In fullscreen they hold off the idle lock (a gamepad does not count as input).
`ALT+Tab` leaves one without minimising it: it stays fullscreen, on a workspace of its own. Their dialogs and launchers, and Steam's, keep
the size they ask for; every other window, Steam's main one included, opens tiled.

A native Linux game goes by a class of its own (`hyprctl clients` shows it). To treat it the
same way, add to `~/.config/hwe/hypr.lua`:

```lua
hl.window_rule({ match = { class = "^(factorio)$" }, idle_inhibit = "fullscreen" })
```

Variable refresh is off: with it some monitors flicker, or go black when frames come slowly, as
in a cutscene. To try it on fullscreen windows, add `hl.config({ misc = { vrr = 2 } })` to the
same file; if the screen goes black, take the line out again.

SDL games open on Wayland and fall back to X11 by themselves. One that carries an SDL older
than 2.0.16 (2021) may stop with `wayland,x11 not available`; give it the driver by name, in
Steam through the game's launch options: `SDL_VIDEODRIVER=x11 %command%`.

## Main keybindings

`SUPER+T` terminal · `SUPER+N` files · `SUPER+B` browser · `SUPER+R` launcher ·
`SUPER+Return` answer the notification on screen · `SUPER+SHIFT+N` do not disturb ·
`ALT+Tab` last used window (hold `ALT` to go further, `SHIFT` back) · `SUPER+Q` close · `SUPER+V` floating · `SUPER+F` fullscreen · `SUPER+←↑↓→` focus ·
`SUPER+SHIFT+←↑↓→` move the window · `SUPER+1..0` workspaces · `SUPER+X` scratchpad ·
`SUPER+S` then `1..9` save session · `SUPER+S` then `SHIFT+1..9` restore session ·
the band spells out the mode's keys while it lasts; an operation, repeated `SUPER+S`, Escape
or unrelated input returns to normal bindings ·
`SUPER+L` / `SUPER+Escape` lock · `SUPER+Space` us↔ru layout ·
`SUPER+SHIFT+T` theme · `SUPER+SHIFT+W` wallpaper · `SUPER+SHIFT+E` power menu ·
`SUPER+/` bind cheatsheet · `SUPER+C` clipboard · `SUPER+SHIFT+C` colour picker ·
`SUPER+ALT+R` / `SUPER+ALT+S` screen recording (whole / region) ·
`Print` screenshot → clipboard · `SHIFT+Print` region → clipboard ·
`SUPER+Print` region → `~/Pictures` ·
`SUPER+SHIFT+Print` / `SUPER+P` region with annotation → `~/Pictures`.
