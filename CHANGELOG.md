# Changelog

Format — [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
versioning — [Semantic Versioning](https://semver.org/).

The version lives in `bin/hwe` (`HWE_VERSION`). The release workflow will not publish
a tag that disagrees with it, and a test pins it to the newest entry in this file — so
the three sources cannot drift apart.

## [Unreleased]

## [3.5.1] — 2026-12-30

[Browse all 36 wallpapers](https://github.com/valentinesowl/hyprwe/blob/v3.5.1/assets/wallpaper-previews/README.md) · [Watch the desktop demo](https://github.com/valentinesowl/hyprwe/blob/v3.5.1/assets/demo.mp4?raw=true)

### Added

- Each of the 12 built-in themes now comes with three wallpapers. **World**
  takes you into a scene, **Matter** explores a texture, and **Silence**
  leaves room for your windows. Press **Super+Shift+T** and use **←/→**
  to preview the collection, or **Super+Shift+W** to browse the current theme.
- Run `hwe demo` in your terminal to see the hyprwe logo, animated wave and
  palette from the desktop gallery in your current theme. Press `q` or
  `Ctrl+C` to return to the shell.
- The Zsh alias `xcp` sends standard input to the Wayland clipboard via `wl-copy`.

### Changed

- Your saved wallpaper still takes priority. Without a saved choice, hyprwe
  uses the theme’s animated default when supported, then the first numbered
  artwork, then the generated background. Personal images in
  `~/.config/hwe/themes/<name>/wallpapers/` appear beside the built-in collection.
- Both READMEs now play the desktop demo inline and show a static cover
  when reduced motion is enabled.

### Fixed

- Mocha’s drifting lights now fade smoothly across the wallpaper and theme
  preview. The square edges around them are gone.

## [3.5.0] — 2026-12-30

[Watch the 44-second demo](https://github.com/valentinesowl/hyprwe/blob/v3.5.0/assets/demo.mp4?raw=true) · [Browse all 18 screenshots](https://github.com/valentinesowl/hyprwe/blob/v3.5.0/assets/screenshots/README.md)

### Added

- Open the full-screen picker with **Super+Shift+T**. Use **↑/↓** to browse
  themes and **←/→** to try their wallpapers. **Enter** applies the pair,
  **Esc** cancels, and **Alt+A** toggles the lighting in the preview.
- The [gallery](https://github.com/valentinesowl/hyprwe/blob/v3.5.0/assets/screenshots/README.md)
  shows all twelve themes and three desktops. Some captures use personal
  wallpapers. The original images are not bundled with hyprwe.

### Changed

- Each built-in theme has its own lighting and title typography. All twelve
  share Void’s window rounding and gaps. Custom themes can opt in with
  `[params].atmosphere`.
- Menu headings, notification labels, panel clocks and lock-screen dates
  follow each theme’s typography. Rust uses BlexMono and Ember uses Lilex
  for consistent Latin and Cyrillic text at the same terminal size.
- Focus lighting follows the active window. Neon keeps its animated rain
  in the theme picker. Its wallpaper stays still while turquoise and scarlet
  drift around the focused window on a 21-second cycle.
- Void, Garden, Ember, Amethyst and Crimson each have their own slow
  movement in the light around the focused window. Set `anim_speed = 0`
  to keep the glow still.

## [3.4.0] — 2026-12-30

### Changed

- Left-click the sound icon to choose an output device in the mixer. Right-click
  toggles mute. Scroll to adjust the volume in 5% steps.
- Cached VM images must match their manifest and checksum. Rebuild local Ubuntu
  images cached without a manifest.

### Fixed

- A failed Ubuntu guest unmount preserves the build directory. VM deletion checks the
  confirmed UUID and storage paths. Rebuild prepares the replacement disk and seed first.
- Image verification checks the signing key against the selected distribution's fingerprint.
- Updates check compatibility before changing linked configs. Theme and installation
  backups now preserve symlinks and KDE colour schemes. Shell rollback uses recorded state.
- Arch install retries keep the current package databases. VM autologin requires explicit
  provisioning. NVIDIA module detection ignores comments.
- Session clearing requires the full option. Invalid snapshots and incomplete restores
  report errors. Only the focused screen handles the notification shortcut.
- Picker clients detect a lost request. The test jobs require both Node.js and Lua.

## [3.3.1] — 2026-12-19

### Fixed

- **The screen no longer goes black in games.** 3.2.0 turned variable refresh on for
  fullscreen games, and some monitors lose the picture with it when frames come slowly: in a
  cutscene, or while settings are applied. It is off by default again.
- **Steam's main window stays tiled.** Since 3.2.0 it could end up floating over the others.

## [3.3.0] — 2026-12-19

### Added

- **`ALT+Tab`** goes to the last used window on any workspace; hold `ALT` to go further,
  with `SHIFT` back. A fullscreen game moves to a workspace of its own, still fullscreen.
- **The Bluetooth menu forgets devices**, and marks one whose pairing was not saved
  (`pair again`). Such a gamepad looks connected, but none of its buttons work.

## [3.2.0] — 2026-12-19

### Added

- **yay comes with hyprwe.** `hwe install` sets up the AUR helper on Arch, and `hwe update`
  offers it on a machine that has none. A paru you already use is kept and used instead.
- **Variable refresh for fullscreen games and video**, on displays that have it. The desktop
  keeps a fixed rate, where some panels would flicker.

### Fixed

- **The screen no longer locks in the middle of a game.** A gamepad does not count as input,
  so the idle lock came after five minutes of play. Fullscreen Proton and Wine games,
  gamescope and Steam now hold it off.
- **Dialogs and launchers of Steam and games keep their own size** instead of being stretched
  into a tile. Windowed games are no longer see-through.
- **SDL games built without Wayland start.** They were told to use Wayland only and failed;
  now they fall back to X11, and the rest still open on Wayland.

## [3.1.0] — 2026-12-18

### Added

- **Windows condense out of the fog and dissolve back into it.** A new window fades in
  while it grows from 97% (550ms), a closing one fades out to 98% (380ms), and the
  neighbours make room at once, without overshoot (350ms), so a new window never lands on
  the one it joins. All on the fog's curves; `anim_speed` still scales them.

- **A new wallpaper fades in.** `hwe wall` and a theme switch no longer cut the picture:
  the old one fades out to the fog's ground and the new one fades in once it has loaded —
  so does the first picture of a session.

- **The launcher calculates.** A query that starts with `=` is arithmetic: `+ - * / % ^`,
  parentheses, `0x` and `0b`, `pi`. Enter copies the result.

- **Do not disturb** (`SUPER+SHIFT+N`). Notifications go straight to beads and only critical
  ones are told; `QUIET` stands on the band meanwhile, and a click on it ends it.

- **The clipboard history shows pictures**, the chosen one beside the list. They are cached
  in `~/.cache/hwe/clip`, which follows the history.
- **The clipboard history can be cleared where it is read**: `Del` forgets an entry,
  `Shift+Del` clears everything after a confirmation. The command center has it too.

- **Bluetooth on the band.** Its menu turns it on and off, connects known devices and shows
  their battery, and finds and pairs new ones. Blueman stays in the tray and asks for
  pairing codes.

### Fixed

- **The login screen is enabled on a fresh machine.** systemd answers "not-found" about a
  missing display manager, and `hwe install` took that for another one and left SDDM off, so
  the machine booted to a TTY. `hwe update` enables it on a machine left that way — once, so
  SDDM you disable yourself stays disabled.
- An NVIDIA card older than Turing no longer ends the install: Arch dropped `nvidia-dkms`.
  Such a card stays on nouveau and the install names its AUR driver.
- A failed initramfs rebuild is no longer reported as "NVIDIA configured"; the install ends
  with a warning not to reboot.
- `hwe install` refused every system whose language is not English: the Hyprland version
  was looked up under its English label in pacman's (and apt's) translated output, so it
  stopped with "Hyprland >= 0.57.0 is required", whether Hyprland was installed or not. A
  version that cannot be read is now reported as such, not as too old.
- **The wallpaper is sharp again.** The band's fog and the mist in the gaps laid a blurred
  copy of the picture over the whole screen (their soft masks let everything through);
  they now stay in the band and around the focused window.
- **The workspace pillars hold on a light wallpaper.** The fog now condenses under each
  pillar as it does under the words on the right, instead of leaving them on the bare
  picture.

### Changed

- **Neon is set in Monaspace Neon** instead of 0xProto, whose slab-like ends tire the eye
  over a working day. `ttf-0xproto-nerd` is no longer installed; an existing install keeps
  the package until you remove it.

## [3.0.0] — 2026-12-02

### Added

- **BREAKING: hyprwe draws its own desktop: one shell, in the fog language.** A Quickshell config
  (`config/quickshell/hwe`, started by `hwe shell start`) replaces Waybar, Mako, SwayOSD and
  Rofi. A thin line of fog runs along the top of each screen with the workspaces, the tray,
  network, sound, brightness, the night light, pending updates, the battery, the keyboard
  layout and the time; the fog thickens under each word exactly as much as the wallpaper
  needs for 4.5:1. Notifications are told on that line — `SUPER+Return` answers one, a right
  click puts it away, and unanswered ones gather as beads at its end, every one of them, with
  their gist on pointing and a list behind `+N`. The volume, microphone and brightness keys
  surface the levels at the right edge. The launcher (`SUPER+R`, most-used first) and every
  hwe picker write their query on the line; themes and wallpapers are pictures, and the key
  that opened a picker closes it. While `SUPER+S` holds the number keys they are spelled out
  there, and `hwe update` fills a stretch of the line as it goes.
- `hwe shell <start|restart|stop|status>` runs the desktop shell; `hwe doctor` checks that
  it is installed, themed, running and the one holding notifications.

### Changed

- **Windows speak the same language.** A neutral border of `fg_dim` that dissolves downward
  replaces the per-theme rotating gradient, and a workspace switch dissolves sideways in
  step with the shell. Windows you are not in are not dimmed: a terminal beside the one you
  type in stays as legible.
- **hwe's pickers talk to the shell directly** through `scripts/pick.py`, not through Rofi's
  command line. `hwe theme pick` and `hwe wall pick` answer with the chosen row's number, so a
  label never has to round-trip.
- `hwe update` moves a machine onto the shell in one run: it removes the `~/.config/waybar`,
  `mako` and `rofi` links and the files hwe generated behind them, installs Quickshell and
  starts the shell, which stops the programs it replaced — no new login needed. The
  packages stay installed — removing software is yours to decide.
- **The lock screen and the login greeter are one calm screen.** The 94% slab and the
  framed fields are gone: the picture is softened and evenly fogged, the time and date sit
  above, the password is typed on a hairline that dissolves at both ends, and acts
  (log in, session, reboot, shutdown) are words. The fog's density is computed per theme —
  the least that keeps every word at 4.5:1 over a black, a white and a grey picture — so
  the wallpaper still shows through. Failures and Caps Lock are marked by a dot of the
  theme's urgent colour; text stays in the text colour.
- The greeter's session label now shows the session's name instead of "default".

### Removed

- **BREAKING: Waybar, Mako, SwayOSD and Rofi**, with their configs, templates,
  `scripts/wbstat.py`, `wbupdates.py`, `wbmerge.py` and the personal `waybar.jsonc` layer:
  the shell has no widget composition to merge, and an existing `~/.config/hwe/waybar.jsonc`
  is no longer read. The CPU, memory and temperature glyphs are not carried over.
- **BREAKING: theme keys for the replaced surfaces** — `bar_*`, `border_gradient`, `border_angle`,
  `border_animate`, `border_inactive`, `[font]` `bar`/`launcher`/`notify` and the `[ui]`
  table. Older themes still load; these keys are ignored without a warning.
- **The bottom Control Shelf is gone.** `hwe control`, its `SUPER+SHIFT+Up` binding and the
  packages only it needed (`python-gobject`, `gtk4`, `gtk4-layer-shell`, `pkgconf`) are
  removed. Its controls live on in `hwe center` (`SUPER+A`) and the `hwe` commands.

### Fixed

- Installing a second time dropped the end marker of hwe's block in `~/.zshenv` (since
  2.0.0): a third install then refused the file, and `hwe uninstall` would have removed
  every line after the block. The block is written whole again, and a damaged one heals
  on the next install.

### Known limits

- Ubuntu's archive does not package Quickshell, so hyprwe on Ubuntu comes up without the
  desktop shell until it does: no band, no launcher and no hwe pickers (`hwe center`,
  `hwe power`, theme and wallpaper pick); a fresh install has no notification daemon either.
  The installer and `hwe doctor` say so.
- Verified on Arch with one monitor; several monitors are not yet verified.
- Reduced motion (`local reduced_motion = true`) calms Hyprland's animations but not yet the
  shell's own motion.

## [2.2.0] — 2026-11-16

### Added

- **The bottom Control Shelf brings hyprwe workstation controls into one place.** `SUPER+SHIFT+Up`
  or `hwe control` shows appearance and compiler coverage, current window geometry, session
  snapshots with direct actions, configuration layers, health and updates. All controls remain
  visible together. General system controls belong to a separate upper shelf.
- **The workstation has one keyboard-driven command center.** `SUPER+A` or `hwe center`
  opens Themes, Sessions, System, VM rehearsal and desktop Utilities through the existing CLI
  commands. Reports stay in the menu, long operations retain a visible terminal, and snapshot
  replacement and destructive VM actions use Cancel-first graphical confirmations.
- **The theme compiler now exposes interaction design tokens.** The optional `[ui]` table
  controls command-center geometry, spacing, radii and type hierarchy, with defaults derived
  from the existing `[params]` and `[font]` contracts.

### Changed

- **The Control Shelf presents window geometry, session snapshots and configuration sources
  clearly.** Outlined windows, a snapshot timeline, aligned source actions and quiet buttons
  keep the workstation controls readable. Source files open in `$EDITOR` with Nano as the
  packaged default; GUI editors launch directly without a spare terminal.
- **Session mode stays visible in Waybar.** A quiet text indicator with an accent underline
  keeps `1–9 save · Shift+1–9 restore · Esc` on screen for the entire mode.

### Fixed

- **Session hotkey mode is visible and always has an exit.** Waybar shows its keys while active;
  save/restore, repeated `SUPER+S`, Escape, unrelated input and clicking the indicator return
  to normal bindings. `SUPER+SPACE` switches keyboard layouts even inside the submap.
- **Applications launched by session restore no longer inherit the Control Shelf's GTK4
  layer-shell preload.** Other explicit preload entries are preserved.

### Verification

- The full `just check` suite passes: 982 Python tests, 321 Bats tests and all linters.
- Live Arch / Hyprland 0.57.2 spot checks cover Control Shelf opening and closing, its complete
  layout, quiet session-mode display and automatic submap reset.
- All newly added GTK, GObject introspection, pkg-config and Nano package mappings resolve
  in a clean Ubuntu resolute APT installation simulation.

## [2.1.1] — 2026-11-16

### Changed

- **Public branding consistently uses hyprwe.** GitHub release titles and the social preview
  use the project's public name, and the README hero and social card show the current desktop
  and theme picker.

### Fixed

- **Fresh Arch VMs fully upgrade the base image before installing bootstrap packages.**
  Refreshing package databases and selectively installing packages onto an old snapshot could
  pull OpenSSL 4 beside libraries built for OpenSSL 3, failing cloud-init before HWE cloned or
  installed the project. Ubuntu keeps its existing cloud-init upgrade path.

### Verification

- Clean Arch x86_64 deployment verified end-to-end through `hwe vm rebuild --uncommitted`:
  cloud-init completes without errors, no systemd units fail, `hwe doctor` reports no drift,
  and Hyprland 0.57.2 starts with its monitor, Waybar and Mako after the provisioning reboot.
- The full `just check` suite passes: 961 Python tests, 303 Bats tests and all linters.

## [2.1.0] — 2026-11-15

### Added

- **Ubuntu 27.04 joins the disposable VM workflow as an experimental target.** The new
  `bin/build-ubuntu-cloud` builds a local NoCloud-ready qcow2 image from Canonical's signed
  Ubuntu Base, verifies it against the pinned CD-image signing key, records provenance and
  installs it into HWE's image cache. `HWE_VM_DISTRO=ubuntu hwe vm up --uncommitted` then
  rehearses the current working tree through the normal `hwe install` path.
- **More portable VM execution.** HWE selects KVM with host CPU passthrough only when it is
  actually usable and otherwise falls back to QEMU/TCG with a compatible CPU model. Ubuntu
  guests log the kernel and cloud-init to both graphical and serial consoles.

### Changed

- **Ubuntu VM provisioning now preserves working APT sources and fails honestly.** cloud-init
  uses the current `apt.preserve_sources_list` schema, leaves Netplan to HWE and reboots only
  after the installer creates a success marker. After packages arrive, Netplan hands the guest
  to NetworkManager instead of leaving two competing network managers.
- **VM applications prefer compatibility over driver-specific OpenGL paths.** Virtual machines
  export `LIBGL_ALWAYS_SOFTWARE=1` to session applications, avoiding broken EGL setups such as
  Kitty under virgl. Bare-metal graphics configuration is unchanged.

### Fixed

- **The custom Ubuntu image boots reliably.** It includes initramfs-tools, validates the BIOS
  GRUB modules, kernel, initramfs and configuration, and settles the ext4 journal before the
  qcow2 export so GRUB can see the files it installed.
- **A failed `virt-install` removes its temporary VM disk and seed.** Cleanup now covers both
  normal returns and error exits.
- **Session restore refuses to spawn applications without an available monitor.** This turns a
  headless or transitional compositor state into an explicit error instead of invalid geometry.
- **Ctrl+Backspace deletes a word in Kitty/Zsh with both CSI-u and legacy encodings.**
- **Mako notification spacing no longer doubles the last card's outer margin.**
- **Release metadata stays consistent.** README Status sections, release badges, CHANGELOG
  comparison targets and per-release links are pinned to `HWE_VERSION` by tests.

### Verification

- Clean Ubuntu 27.04 x86_64 deployment verified end-to-end through `build-ubuntu-cloud` and
  `hwe vm rebuild --uncommitted`: cloud-init completes without errors, `hwe doctor` reports no
  drift, NetworkManager reconnects after reboot, DNS/HTTP work, and Kitty opens through
  Hyprland with software GL. Ubuntu 27.04 remains experimental; this is one validated VM
  configuration, not the full release matrix or an NVIDIA verification.
- The full `just check` Python, Bats and lint suite passes.

## [2.0.5] — 2026-11-14

### Fixed

- **The package-update badge reliably reappears after a zero-update state.** Valid Pango
  markup lets Waybar display the available count, while native polling with an hourly cache
  preserves prompt package-database refreshes without a long-running helper.

## [2.0.4] — 2026-11-13

### Added

- **Two new complete themes.** `mono` is a neutral black-and-white grotesque with a
  six-second rising-smoke animation; `rust` combines an industrial post-apocalyptic palette
  with a new brushed-steel, oxidation and pitting wallpaper generator and hazard identity card.
- **Animated wallpapers through awww.** Static images and looping GIFs share one backend on Arch;
  Ubuntu retains the static hyprpaper fallback. Hyprlock and SDDM always receive a static poster.
- **Hourly package-update badge in Waybar.** Arch uses `checkupdates`, Ubuntu uses a read-only
  APT simulation. The badge hides at zero, lists updates in its tooltip and refreshes within
  ten seconds after a local package-database change instead of waiting for the next hourly check.
- **User-layer wallpaper libraries.** Photos and GIFs in
  `~/.config/hwe/themes/<name>/wallpapers/` appear beside generated wallpapers; the legacy
  in-checkout directory remains supported.

### Changed

- **The theme gallery now holds all twelve themes in a compact 4×3 grid.** Selection outlines
  use uniform padding without clipping the cards.
- **Light themes are more legible.** Their tray uses the theme accent with contrasting
  `on_accent` icons, while soft accents, terminal colours and warning indicators clear the
  required contrast thresholds.

### Fixed

- **Animated wallpapers no longer stall theme and wallpaper pickers.** Thumbnails decode only
  the first GIF frame, and awww's animation cache is invalidated only when the GIF changes.
  Regenerating a GIF at the same path still refreshes the running animation correctly.

## [2.0.3] — 2026-11-11

### Added

- **Visible action feedback through themed mako notifications.** Theme and wallpaper apply,
  screenshots, recording, session save/restore, night light and config errors now report
  success, cancellation, warnings or failure without losing normal CLI output. `libnotify`
  (`libnotify-bin` on Ubuntu) is an explicit dependency; Hyprland's translucent popup is
  never used as a fallback.
- **Safer, more discoverable interaction.** `hwe screenshot` owns clipboard, region, file
  and annotation workflows with distinct success/cancel/error results. Logout, reboot and
  shutdown require a second, Cancel-first confirmation. `SUPER+S` displays the session keys.
- **Persistent reduced motion.** `local reduced_motion = true` in `~/.config/hwe/hypr.lua`
  disables Hyprland animations, blur, the infinite border loop and generated Waybar
  transitions. Normal installations retain calm 220ms workspace/indicator transitions.
- **Accessible login screens.** SDDM gains keyboard focus, session/layout selection,
  Caps Lock text, password visibility and on-accent ink. Hyprlock adds a scheme-aware scrim,
  layout and live Caps Lock feedback.

### Changed

- **All shipped themes are tuned for legibility.** Meaningful small text clears 4.5:1,
  including dim/accent/urgent roles and selected rows with derived `on_accent`/`on_urgent`.
  Tests include real alpha-composited bar and access-screen backgrounds over control wallpapers.
  The bar stays a quiet 28px glyph strip with full-height targets and no undersized Void typography.
- **Waybar communicates state without visual noise.** The tray leads the right-hand group,
  followed by custom monitors, hardware indicators, layout and the glyph-only night-light
  toggle. Exact values and mouse actions live in tooltips. Temperature appears only near
  warning, and active workspaces retain a shape marker.
- **The theme picker is a quiet 5×2 gallery of graphic identity cards.** Each card combines
  the theme palette, typeface and a distinctive motif over a softly blurred, darkened wallpaper;
  fake desktop widgets are not used. All ten shipped themes fit at once, custom themes get cached
  generated cards or a text fallback, and selection is an accent outline rather than a filled card.
  Enter applies; Escape cancels without temporary theme state.
- **Light themes use the complete scheme.** Kvantum selects `KvArc`/`KvArcDark` while preserving
  an explicit `HWE_KVANTUM_BASE`; SDDM and hyprlock use scheme-coloured 94% scrims.

### Fixed

- Mako's opaque rounded surface no longer gets a translucent square backdrop from a Hyprland
  layer-blur rule. Notification categories distinguish success, warning and error.
- The night-light module emits one line of valid JSON, so the moon remains visible in Waybar.
- Rofi selected rows use derived readable ink, and theme-picker display labels cannot corrupt
  the directory name passed to `hwe theme apply`.
- Removed the obsolete `general:grace` option rejected by hyprlock 0.9.7.

## [2.0.2] — 2026-11-10

### Added

- **`hwe session` saves and restores named desktop snapshots.** `save`, `restore`, `list`
  and `clear` cover every mapped window, workspace and monitor. Restore launches missing
  applications and applies tiled geometry through a Lua layout provider, without closing
  current windows or enabling automatic floating. Snapshots are atomic, private and never
  restore themselves automatically. `SUPER+S` followed by `1..9` saves a slot, and
  `SUPER+S` followed by `SHIFT+1..9` restores it; scratchpad moves to `SUPER+X`.

## [2.0.1] — 2026-11-09

### Fixed

- All application windows open in the BSP layout: automatic floating rules are removed.
  Kitty's client maximize requests are suppressed too, so a new terminal stays tiled
  instead of expanding over the desktop. Manual floating and fullscreen controls remain available.

## [2.0.0] — 2026-11-09

### Changed

- **BREAKING: Hyprland configuration moves to Lua for Hyprland 0.57+.** `hyprland.lua`
  requires separate environment, monitor, appearance, theme, input, keybinding, rule and
  autostart modules. Binds carry descriptions, autostart uses `hyprland.start`, and IPC
  uses the Lua dispatcher syntax. Other Hypr* tools keep their `.conf` format.
- **Themes generate one atomic `theme.lua`.** Lua values are explicitly serialized, the
  complete template set is staged before deployment, and a failed render leaves live
  configuration unchanged. Legacy hyprlang modules and theme templates are removed;
  stale generated `colors.conf` and `theme.conf` are deleted only after a successful render.
- **`hwe keys` reads registered binds from `hyprctl binds -j`**, including personal ones,
  instead of parsing the static keybinding file.
- **Install and update require Hyprland >= 0.57.0 before deployment.** Ubuntu 27.04 is an
  experimental target; Ubuntu 26.04 and other unverified distributions get an early,
  explanatory refusal. HWE 1.4.x `legacy-conf` remains the path for Hyprland 0.53–0.56.

### Fixed

- Existing `~/.zshenv` content is preserved through managed-block install, repeat updates
  and uninstall; backups are retained. `HWE_NO_ZSH=1` is remembered without sourcing state.
- A customised legacy `~/.config/hwe/hypr.conf` stops update before deployment until the
  user creates `hypr.lua`; the old file is never converted, executed or deleted silently.
- Hyprland animation declarations use the `bezier` key, and Mako uses its current
  `icon-border-radius` option. Config checks now catch nested Lua errors with
  `Hyprland --verify-config` and discover the compositor instance from SSH.
- Version gates read the installed binary rather than an older compositor that is still
  running after a package upgrade, so installing 0.57 no longer looks like 0.56.

### Verification

- Clean Arch VM and live installation verified with Hyprland 0.57.2; the complete
  `just check` suite passes. Ubuntu 27.04 remains experimental, and NVIDIA setup
  remains unverified on real hardware.

## [1.4.2] — 2026-07-22

### Added

- **`hwe doctor` checks the screen-sharing stack** — the chain Zoom/Discord/OBS stand
  on: pipewire (socket-activation aware), wireplumber, the xdg-desktop-portal pair, and
  the classic silent killer — a systemd user environment without `WAYLAND_DISPLAY`,
  which starts every portal blind and leaves the picker empty. Bus-activated portals
  that merely haven't been asked yet are not called drift; a failed unit is.
- **`hwe doctor --report`** — the same host check as one colour-free fenced block with
  a machine header (version, commit, distro, kernel, session, Hyprland, GPU), ready to
  paste into an issue: `hwe doctor --report | wl-copy`.

## [1.4.1] — 2026-07-21

### Fixed

Findings of a fresh-eyes audit: a clean-room VM, the README followed verbatim, every
rough edge written down. (The same session gave the README its hero shot — a live
desktop minutes after that very install.)

- **The install no longer quizzes the newcomer mid-transaction.** pacman used to ask
  which `jack` and which qt6-multimedia backend to take — questions whose answers the
  project already knows. `pipewire-jack` and `qt6-multimedia-ffmpeg` are now named in
  `pkg/core.lst` (on Ubuntu the backend ships inside `libqt6multimedia6`; the map says so).
- **The post-install hint follows the configured login path.** A manual install inside a
  VM sets up tty1 autologin — and then pointed the user at "the SDDM greeter", a login
  screen that machine will never show.
- **`hwe wall restore` now asks the real question.** It used to wait for hyprpaper's
  socket *file* — which a dead daemon's leftover satisfies while the connection is
  refused — and then applied the wallpaper exactly once. Now it retries the apply itself
  (slow software-rendering starts included), and hyprpaper's own output goes to
  `~/.cache/hwe/hyprpaper.log` instead of `/dev/null`, so a black desktop leaves evidence.
- When a package transaction dies even after retries, the error now names the usual cure
  on Arch: `sudo pacman -Syu`, then re-run.

## [1.4.0] — 2026-07-21

The daily-driver release: the environment starts caring for the day itself — warm light
after sunset, displays that follow the dock — and the personal layer learns to ship
better defaults without ever touching what is yours.

### Added

- **Monitor profiles on hotplug (kanshi).** Dock and the layout follows; undock and it
  snaps back. The profiles are yours in `~/.config/hwe/kanshi.conf` (kanshi's `include`
  reaches the personal layer directly — no bridge needed); the tracked config exists
  because kanshi refuses to start without one, and an empty profile list idles harmlessly.
  Same package name and version on Arch and Ubuntu.
- **Night light: `hwe sunset` + a bar toggle.** hyprsunset joins the stack (4000 K from
  21:00, back at 07:00 by default); the moon at the bar's right edge shows its state —
  accent while tinting, dim while off — and a click toggles it. The toggle is start/stop
  by design: stopping drops the tint instantly, starting re-reads the schedule and applies
  what belongs *now*. The schedule is yours, in `~/.config/hwe/hyprsunset.conf`, bridged
  to the only path hyprsunset reads by a gitignored symlink. On Ubuntu the archive does
  not carry hyprsunset (the PPA does): the module hides, nothing breaks.
- **Shipped defaults in the personal layer can finally evolve.** `provision/userlayer.sums`
  is an append-only history of every skeleton version ever shipped; a layer file still
  matching it was never edited and silently follows new defaults, while an edited file
  stays untouched — same promise as before. New: `hwe update --reset-defaults` restores
  the shipped defaults deliberately, backing your versions up as `*.hwe-bak`.

- **Issue forms** (`.github/ISSUE_TEMPLATE/`): a bug report that asks for `hwe version`,
  the platform and `hwe doctor` output, and a one-field idea form. The bar is kept low on
  purpose — blank issues stay enabled, and both languages of the project are welcome.
- **`assets/social-preview.png`** — the theme gallery padded to the 2:1 GitHub's social
  preview expects, regenerated by `just gallery` alongside the gallery itself.

### Fixed

- **The theme picker's selection is legible again.** The selected tile was marked by an
  accent wash at 0.20 alpha, which drowned in bright wallpapers under the blur. The wash
  is now twice as strong and carries a 2px accent ring, separated from the tile's own
  border by the mat — visible regardless of what is behind the window. The grid geometry
  is unchanged (the ring is paid for out of the mat's padding).

### Changed

- **README: the last Arch-only leftovers now speak both languages of the project.** The
  clone step, the install summary, the system-upgrade note, the NVIDIA paragraph, the
  personal-layer package lists and the repository layout all state what happens on Ubuntu
  (apt.map translation, AUR skipped with a notice, NVIDIA automation being Arch-only,
  both pinned cloud-image keys).

## [1.3.2] — 2026-07-20

The debt left by the 1.3.1 review pass, paid — plus the lifecycle made self-consistent.
No change to the public `hwe` interface; the one behavioural change is where HWE keeps
its own state.

### Changed

- **The applied-theme marker and each theme's wallpaper choice moved out of the checkout**
  into the user layer (`~/.config/hwe/themes/`). They lived inside the clone, so replacing
  it — advertised as safe for your state — forgot the applied theme, and the next
  `hwe update` skipped its re-apply, leaving the fresh clone's generated configs unbuilt.
  Existing installs migrate on first read; nothing to do by hand.

### Added

- **`just lint-py` / `just fmt-py` now work on Ubuntu.** The 26.04 archive packages
  neither `ruff` nor `uv` (measured, under any name), so where native ruff is absent the
  recipes run it through uv: `pipx install uv` once — pipx is packaged — and uvx fetches
  ruff on first use. Same tool, same `pyproject.toml`, two delivery channels; `actionlint`
  (`just lint-ci`) has no such door and remains an honest gap.

- **CI runs the Python suite on Ubuntu too** (`pytest (Ubuntu)`, `ubuntu:26.04`
  container). The archive's ImageMagick is version 7 with the `magick` binary, so all
  461 tests run there — including the end-to-end preview render, no skips.

### Fixed

- **`hwe update` reconciled the machine with pre-pull code.** Bash keeps the functions
  it sourced, not the files the pull rewrites, so a release that changed the deploy
  contract only took effect on the *next* update — and a release adding a user-layer
  skeleton file could break the following Hyprland reload in between. When the pull
  moves HEAD, update now re-execs the freshly pulled `bin/hwe` once (loop-guarded), so
  the reconcile steps always run the code of the commit they are laying down.

- **`hwe vm`'s missing-tool hints named Arch packages on Ubuntu hosts.** The VM-host
  tools live in no package list, so the map never learned their Debian names:
  `libvirt` → `libvirt-daemon-system libvirt-clients`, `qemu-base` →
  `qemu-system-x86 qemu-utils`, `libisoburn` → `xorriso` — each measured against the
  real 26.04 archive, binary-to-package (`virt-install` passes through unchanged; the
  archive packages it under that very name). The apt.map watchdog now resolves every
  right-hand side the map asserts, not just what the lists reach, so these hint-only
  entries are watched for drift like the rest.

- **`hwe vm up` on a detached HEAD died late and cryptically** ("local branch 'HEAD'
  not found") — `rev-parse --abbrev-ref` prints the literal `HEAD` there. It now refuses
  up front with the same message `hwe update` uses, naming the fix.

- **A wallpaper stem two files answer to no longer resolves silently.** `sunset.jpg`
  beside `sunset.png` drew two identical picker rows sharing one thumbnail cache slot,
  and `hwe wall set sunset` took whichever sorted first. The picker now shows the full
  filename where the stem is ambiguous (thumbnails get path-unique cache names), and
  `wall set` refuses an ambiguous name, spelling out the candidates.

- **The package map's drop marker is now held to its exact shape** — a map line reading
  `satty<TAB>- ` (trailing whitespace) would have sailed past the exact `-` match and
  emitted a literal `-` as a package name. A test now pins every map line to
  `name TAB value`, the same way fonts.lock's format is pinned.

## [1.3.1] — 2026-07-20

A correctness and safety pass over the surface 1.3.0 opened. No new features and no
change to the public `hwe` interface — every entry below is a bug that could bite.

### Fixed

- **`hwe install` and `hwe uninstall` ignored their arguments**, so `hwe uninstall --help`
  tore down the config symlinks on the spot and `HWE_ASSUME_YES=1 hwe install --help` ran a
  full install. Both answer `help` now, reject stray arguments, and uninstall confirms first.

- **A hostile theme could read a local file into a committed preview.** A theme's `name`/
  `tagline` is drawn with `magick -annotate`, where a leading `@` makes ImageMagick read a
  file and `%` is an escape; `tagline` was not validated at all. Both are now held to that
  line before they reach an ImageMagick argument.

- **The dev VM's seed ISO was world-readable** at a predictable path in the libvirt pool,
  and it carries the guest's plaintext password — it is now written `0600`.

- **`hwe install` could die silently on NVIDIA hardware.** Under `set -e`, the driver-
  selection and initramfs fallbacks returned non-zero by design and aborted the whole
  install before their handling ran; the status is now absorbed at each site.

- **`hwe vm rebuild`** now confirms before deleting the disks (as `destroy` does) and names
  the VM it will rebuild, so a forgotten `HWE_VM_DISTRO` no longer silently builds a second VM.

- **`hwe clip show`** no longer wipes the clipboard when the picker is cancelled.

- **Missing-tool hints follow the running distro** — a tool absent on Ubuntu suggested a
  `pacman` command for the package under its Arch name; hints now translate the name and use
  the right package manager.

- **`hwe update`** now re-links the CLI and fetches newly-pinned fonts (so `doctor`'s
  advertised fix is real), and `doctor` detects a missing pinned font. The shared
  "is the font installed?" check no longer misreads a present font as absent (a `grep -q`
  SIGPIPE under `pipefail`), which had made the installer re-download a packaged font.

- **`hwe checkconfig` and `hwe doctor`** now share one "config is clean" predicate, so a
  Hyprland build that prints "no errors" cannot raise a red login notification while doctor
  calls the same config fine.

- **`hwe doctor`** counts a non-zsh login shell as drift instead of warning and then
  reporting "no drift", and reads the user via `id -un` so it survives an unset `$USER`.

- **The font watchdog (`fontlock.py --verify`)** stops parsing an archive whose hash already
  failed, and a run that could fetch nothing now fails with a distinct exit code instead of
  reporting success.

- **The theme renderer rejects non-finite numbers** (`inf`/`nan` are legal TOML and slipped
  the bound checks), and no longer places the private `[palette]` into the render context.

- **CLI polish:** `hwe power`, `hwe keys` and `hwe record` answer `help` instead of acting;
  `hwe vm list` lists only HWE's own domains; several usage strings that over-promised were
  corrected; and the post-install hint points at the sanctioned launch path (SDDM / `uwsm`),
  not a bare `Hyprland`.

## [1.3.0] — 2026-07-20

**HWE installs on Ubuntu 26.04, not only on Arch.** Both were brought up end to end
before this was written: the same `config/hypr/` parses with zero errors under
Hyprland 0.53.3 (Ubuntu's own package) and 0.55.4 (Arch, and Ubuntu via an opt-in
archive). The environment is described once and rendered the same on both.

Where the compositor comes from is stated, not assumed — see **Installation** in the
README. By default it is the distribution's own package and nothing new is trusted.

### Added

- **`hwe vm` boots an Ubuntu guest.** `HWE_VM_DISTRO=ubuntu hwe vm up` provisions
  Ubuntu 26.04 the same way it provisions Arch. Each distribution gets its own libvirt
  domain and disk (`hwe-dev`, `hwe-dev-ubuntu`), so the two run side by side and can be
  compared rather than replacing one another. The commands that act on an existing VM
  find it when you have only one, and refuse to guess when you have several.

- **The Ubuntu image is authenticated before it is booted**, by the shape Ubuntu
  actually publishes: one `SHA256SUMS` covering the release directory, detach-signed
  with `SHA256SUMS.gpg`. Both halves are load-bearing — the signature has to verify
  *and* the image's own line has to be in the file that was signed. An image the
  checksum file does not mention is refused rather than treated as unremarkable. The
  signing key is pinned by fingerprint and shipped in `provision/`, as the arch-boxes
  key already was.

- **`HWE_HYPR_SOURCE` — where Hyprland comes from.** The default, `repo`, is the
  distribution's own package: whatever it is, the machine already trusts it. `ppa`
  opts in to a third-party archive with a current Hyprland, and setting that variable
  *is* the consent — it is deliberately not covered by `HWE_ASSUME_YES`, because a
  blanket yes to prompts should never be what extends trust to a stranger.

  Such an archive is confined by apt pinning to the Hyprland stack, so its key cannot
  supply anything else on the machine — normally, adding a PPA grants exactly that.
  Building the compositor from source is not offered: its dependency cluster moves on
  its own schedule, and scripting it would make HWE a build system for someone else's
  compositor.

- **The font a theme asks for and the icons it draws are now two separate
  things.** `[font]` gains `icon_family` (where the bar's and launcher's glyphs
  come from) and `fallback_family` (what to use when the theme's typeface is not
  installed), and every surface renders the three as a chain — kitty gets
  explicit `symbol_map` ranges instead, since it resolves per codepoint rather
  than by fontconfig's ordering.

  Until now the icons rode along inside a patched copy of the text font, so a
  typeface that was not packaged meant no icons either — a bar full of empty
  boxes. Now an absent family degrades to JetBrains Mono with the icons intact.
  Both roles have defaults, so a theme that says nothing keeps working; the
  shipped themes declare them for discoverability, as they do the rest of `[font]`.

- **`pkg/fonts.lock`** — the fonts HWE fetches itself, pinned by SHA-256 and
  verified before use. Today that is one file: the Nerd Fonts glyphs, which no
  distribution outside Arch packages. An entry nobody has pinned is refused, not
  fetched.

  A hash on its own would only promise that you get the bytes the maintainer saw,
  which says nothing about those bytes. `just fonts-lock` gathers what can
  actually be checked before anyone pins: a byte-for-byte comparison against the
  same font from the signed Arch package, a full parse of every table, and what
  the font declares itself to be. It refuses to write a lock while any of that
  fails. A weekly **Font watch** job then re-fetches and compares, so an artifact
  replaced upstream is noticed rather than waited on. None of this proves a font
  is safe, and the tooling says so where it is documented.

### Changed

- Package installation, the drift check and `hwe update` no longer call `pacman`
  directly: they go through a small layer that knows which package manager this
  is, with `pkg/map/apt.map` recording the names that differ elsewhere. On Arch
  nothing changes — the map is a list of differences, and there are none.
  Arch-only steps (the AUR, the NVIDIA driver and its pacman hook) now say why
  they are skipped rather than failing.

- **`pkg/*.lst` means the same thing on both package managers.** It is written in
  Arch's vocabulary *and* Arch's semantics, where a listed package is what you get —
  `pacman` never installs optional dependencies. apt installs `Recommends` by default,
  so the identical list quietly described a different machine: a first Ubuntu build
  came up with 1926 packages and a login screen nobody asked for, because one tray
  applet recommends a desktop shell. Installation on apt now declines recommendations.
  Anything genuinely needed belongs in `pkg/*.lst` by name, where it can be read.

- **The tools HWE itself shells out to are now in `pkg/core.lst`** — `curl`,
  `gnupg`, `tar`, `xz`. They were called by name and declared nowhere: Arch's
  `base` supplies them, so nothing ever noticed, and on a minimal Ubuntu an
  absent one is a failure in our code rather than a missing convenience.

- **`pkg/map/apt.map` is watched, not just written.** It records facts about
  someone else's archive, and archives rename and retire packages; a stale entry
  has no symptom until `hwe install` fails on the first Ubuntu machine that tries.
  A weekly job — and `just apt-map-check` locally — resolves the whole translated
  list against a clean 26.04 container and checks that the packages the map calls
  absent are still absent. It separates "the archive did not answer" from "the map
  is wrong", and refuses to pass when it would have installed nothing, since a
  resolution that does nothing proves nothing.

- The shell suite runs on Ubuntu in CI as well as on Arch. It is the only job that
  exercises the non-Arch paths, and it earned that immediately: adding it is what
  found the four undeclared packages above.

- Package installs on apt are no longer silent. Several wordless minutes on a slow
  mirror are indistinguishable from a hang, and during provisioning the console is the
  only feedback there is.

### Fixed

- **Two of everything on Ubuntu.** Debian-family packages ship systemd *user* units for
  session programs and enable them on install; Arch ships none. HWE starts those same
  programs from `config/hypr/autostart.conf`, so the machine ran two bars, two idle
  daemons racing to lock the screen and two wallpaper daemons on one output. The
  packaged units now stand down — `autostart.conf` is the one owner.

- The VM's automatic login works on Ubuntu. `agetty` lives in a different directory
  there, and the unit that starts it ignores a missing binary, so the tty1 autologin
  simply never happened and said nothing about it. A greeter pulled in as a dependency
  is also stood down, since in a VM the session is reached without a password by design.

- Aliases survive Debian's renamed binaries: `bat` is `batcat` there and `fd` is
  `fdfind`, because the short names were taken. The package map settles what gets
  installed; only the caller can settle what gets run.

## [1.2.0] — 2026-07-19

Making a machine yours without giving up the ability to update it.

### Added

- **A personal layer in `~/.config/hwe/`** — the settings that are yours rather
  than the repository's, kept outside the checkout. `hypr.conf` (sourced last by
  Hyprland, so your displays, input and keybinds override what HWE ships),
  `packages.lst` and `packages-aur.lst` (extra packages for this machine,
  installed and drift-checked exactly like HWE's own lists), and the Waybar
  overrides that already lived there. The files are created once on install and
  never rewritten — `hwe update` only ever puts back one you deleted.

  This closes a collision between two things HWE promised. `config/` is deployed
  by symlink, so personalising the environment meant editing tracked files —
  and `hwe update`'s fast-forward pull refuses to run on a dirty tree. Setting
  up your monitors used to cost you the ability to update. Now `git status`
  stays clean whatever you change, and a pull can never conflict with it.

### Changed

- `hwe doctor host` reports the personal layer: a file of your own is stated as
  such and never counted as drift, a missing one is a finding. `config/hypr/monitors.conf`
  now says where your monitor lines belong instead of inviting an edit in place.

- `hwe update` on a branch with no upstream now names the way out instead of just
  the problem: the exact `git branch --set-upstream-to=…` command when the matching
  remote branch exists, and what is actually missing when it does not. A clone sets
  tracking up on its own, so this is mostly a checkout built locally and pushed
  without `-u`.
- The release badge in both READMEs is a static one, pinned to `HWE_VERSION` by
  `tests/test_release.py`. The dynamic `shields.io/github/v/release` endpoint was
  answering 520 and rendering as broken alt text.

### Upgrading from 1.1.0

`hyprland.conf` now sources `~/.config/hwe/hypr.conf` unconditionally, and Hyprland
treats a missing source file as a config error. `hwe update` creates the personal
layer as its first step after the pull, before anything reloads, so the supported
path needs nothing from you. Updating by hand with a bare `git pull` does not: run
`hwe update` afterwards, or copy the skeleton yourself with
`install -Dm644 provision/userlayer/hypr.conf ~/.config/hwe/hypr.conf`.

## [1.1.0] — 2026-07-19

Lifecycle: keeping an installed machine in line with the repository, and testing a
change before committing it.

### Added

- **`hwe update`** — bring the machine in line with the repository: `git pull
  --ff-only` (safe — it refuses on uncommitted changes or diverged history and
  leaves those to you), relink the configs, re-apply the current theme, install
  packages that are missing (core + dev, AUR best-effort; it asks before
  installing). `hwe update --check` is a read-only drift report and nothing else.
- **`hwe vm up --uncommitted`** (and `hwe vm rebuild --uncommitted`) — deploy the
  working tree into the VM as it is: the branch's history plus everything
  uncommitted on top of it (modified, staged, deleted and new files). Testing a
  change used to require committing it first. The snapshot is built through a
  separate index and a temporary `--shared` clone — your index, working tree and
  branches do not move, and no commit appears in your history. Ignored files stay
  behind: they are generator output, and the guest builds its own.
- **`hwe doctor host`** — check an installed machine for drift: are the `~/.config`
  symlinks intact, are the packages from the lists installed, is `hyprctl
  configerrors` clean, is zsh the login shell. Read-only, it changes nothing.
  Bare `hwe doctor` now means `hwe doctor host`; the former VM prerequisite check
  moved under an explicit **`hwe doctor vm`**.

### Fixed

- Deployment no longer creates inert `~/.config/{color-schemes,kvantum,sddm}` symlinks.
  Those three `config/<name>/` dirs are `theme apply` output that is read from other
  paths (XDG_DATA for the colour scheme, assembled into `~/.config/Kvantum/HWE`,
  installed into `/usr/share/sddm/themes/hwe`) rather than from `~/.config`. The shared
  `_config_is_staging` predicate excludes them from the deploy and from `hwe doctor host`
  alike, so the check cannot diverge from the install.

## [1.0.0] — 2026-07-18

The first stable release. From here on `hwe` is a public interface: breaking changes
to it only ship in 2.0.0.

### Added

- **A dev VM in one command.** `hwe vm up` brings up an Arch VM through
  `libvirt`/`virt-install` (visible in virt-manager), provisions it fully
  automatically with `cloud-init` and deploys the chosen **local** git branch —
  with no push to GitHub. The cloud image is verified by GPG signature against a
  pinned arch-boxes key, with a SHA256 cross-check, before anything is built.
- **One theme engine.** A single `themes/<name>/theme.toml` → the colours of every
  component. A contract of 19 semantic roles, rendered through Jinja2 into
  `config/<app>/colors.*`; a missing role fails the render outright instead of
  painting the screen black. `hwe theme apply` changes the whole desktop live.
- **Ten built-in themes** — eight dark (default, mocha, ember, frost, garden, neon,
  void, amethyst) and two light (**`paper`**, the crisp reference, and **`linen`**,
  soft and warm with a low peak brightness for light-in-the-dark). `neon` is
  cyberpunk / neon-noir. Each comes with a procedurally generated wallpaper and a
  preview card; each one's contrast clears the WCAG threshold (pinned by
  `tests/test_theme_contrast.py`).
- **Light mode** — `scheme = "dark"|"light"` in `[params]`. It switches GTK
  `prefer-dark`, `gsettings color-scheme` and the kitty ANSI swaps (black and white
  stay at their own ends).
- **Your own themes live outside the repository** — `~/.local/share/hwe/themes/`
  (the path is overridable via `HWE_THEMES_USER`). They are built exactly like the
  shipped ones: `list`/`validate`/`apply`/`pick`/`wall` treat both roots the same.
  Your themes never surface in `git status`, never conflict on `git pull` and never
  disappear with a checkout. A theme named like a shipped one **overrides** it —
  `hwe theme list` marks yours as `(yours)`.
- **The `on_accent` role** — the derived "ink" for text on top of an accent fill (the
  solid pill of the active workspace stays readable on any accent). It is picked by
  contrast from `bg_dark`/`fg_white`, is correct in a light theme too, and can be
  pinned in `[sem]`. It is not part of the 19-role contract.
- **`[params]` customisation**: `bar_opacity` (alpha of the bar's backdrop),
  `anim_speed` (window animation speed; `0` disables them), `icon_theme` /
  `cursor_theme` / `gtk_theme`. The rofi window's rounding follows `rounding`.
  `[font].ui_family` is a separate UI font for GTK applications (`Sans` by default),
  so the mono family does not creep into GTK.
- **The bar layout lives outside the theme**: `~/.config/hwe/waybar.jsonc` is deep-merged
  over the generated `config.jsonc` on every apply (`scripts/wbmerge.py`). Move, drop or
  add widgets without editing a generated file.
- **Procedural wallpapers** (`scripts/genwall.py`): six styles (mesh, aurora, voronoi,
  grid, signal, skyline), with the palette taken from the theme. Not a single
  third-party image — everything is computed from the palette, so it ships in the
  repository with no licensing tail. The composition is deterministic per theme name.
- **A modular Hyprland config** — hyprland, kitty, waybar, rofi, mako, hyprlock and
  hypridle wired together with `source` includes.
- **Waybar**: a thin monospaced bar where every indicator is a single Nerd Font glyph
  that morphs with the level; exact values live in the tooltip. The CPU/RAM/temperature
  widgets (`scripts/wbstat.py`) find the sensor by chip name (coretemp, k10temp,
  zenpower, cpu_thermal, acpitz) rather than by hwmon number, and hide themselves when
  there is no sensor.
- **NVIDIA on bare metal** (experimental). The installer detects NVIDIA via `lspci` and
  sets up the driver (open modules for Turing+, proprietary for older cards by chip
  code), DRM modesetting, initramfs modules and a pacman rebuild hook. The driver
  selection logic and the `mkinitcpio.conf` edits are covered by tests
  (`tests/bats/gpu.bats`), but the path itself is **untested on live NVIDIA hardware**.
  `HWE_NO_NVIDIA=1` skips it; `HWE_NVIDIA_DRIVER` pins the package. Intel/AMD are not
  touched by any of this. `hwe uninstall` does not roll it back.
- **The `hwe` CLI**: `vm`, `install`, `uninstall`, `theme`, `wall`, `power`, `keys`,
  `clip`, `record`, `checkconfig`, `doctor`, `version`.
- **An SDDM theme** — a QML greeter, kept in sync with the active palette.
- **Quality gates**: shellcheck + ruff + pytest + bats, all run by the single command
  `just check`, and by the same command in CI.

### Security

- **Theme values are checked for shape before the render, not just for presence.**
  `config/hypr/theme.conf` is sourced by `hyprland.conf`, so a role like
  `accent = "#000000\nexec-once = …"` (`\n` being a legal TOML escape) would append
  arbitrary Hyprland directives to it, executed at login. Colours must be `#rrggbb`,
  numbers must be numbers within their ranges, strings must carry no control
  characters; otherwise nothing renders at all, and `--lenient` does not forgive it.
  An unknown key in `[params]` is not an error — a theme written for a future HWE
  degrades instead of failing.
- **A theme name is validated as a directory name** (letters/digits and `. _ -`, not
  leading with a dot or a hyphen): `hwe theme apply ../../etc` cannot escape the theme
  roots, and a name with a leading hyphen cannot be read as an option.

### Known limitations

- A foreign config in `/etc/sddm.conf.d` left behind by another environment can override
  ours: SDDM reads every file in that directory and the alphabetically last one wins.
  HWE deliberately does not touch files it does not own — removing them is the job of
  that environment's uninstaller. If the login screen looks foreign after
  `hwe theme sddm`, look at what is in that directory.

[Unreleased]: https://github.com/valentinesowl/hyprwe/compare/v3.5.1...HEAD
[3.5.1]: https://github.com/valentinesowl/hyprwe/releases/tag/v3.5.1
[3.5.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v3.5.0
[3.4.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v3.4.0
[3.3.1]: https://github.com/valentinesowl/hyprwe/releases/tag/v3.3.1
[3.3.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v3.3.0
[3.2.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v3.2.0
[3.1.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v3.1.0
[3.0.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v3.0.0
[2.2.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v2.2.0
[2.1.1]: https://github.com/valentinesowl/hyprwe/releases/tag/v2.1.1
[2.1.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v2.1.0
[2.0.5]: https://github.com/valentinesowl/hyprwe/releases/tag/v2.0.5
[2.0.4]: https://github.com/valentinesowl/hyprwe/releases/tag/v2.0.4
[2.0.3]: https://github.com/valentinesowl/hyprwe/releases/tag/v2.0.3
[2.0.2]: https://github.com/valentinesowl/hyprwe/releases/tag/v2.0.2
[2.0.1]: https://github.com/valentinesowl/hyprwe/releases/tag/v2.0.1
[2.0.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v2.0.0
[1.4.2]: https://github.com/valentinesowl/hyprwe/releases/tag/v1.4.2
[1.4.1]: https://github.com/valentinesowl/hyprwe/releases/tag/v1.4.1
[1.4.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v1.4.0
[1.3.2]: https://github.com/valentinesowl/hyprwe/releases/tag/v1.3.2
[1.3.1]: https://github.com/valentinesowl/hyprwe/releases/tag/v1.3.1
[1.3.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v1.3.0
[1.2.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v1.2.0
[1.1.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v1.1.0
[1.0.0]: https://github.com/valentinesowl/hyprwe/releases/tag/v1.0.0
