# hyprwe — Hyprland Workstation Environment

**English** · [Русский](README.ru.md)

[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)
[![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793D1?logo=archlinux&logoColor=white)](https://archlinux.org)
[![Ubuntu](https://img.shields.io/badge/Ubuntu_27.04_experimental-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com)
[![Hyprland](https://img.shields.io/badge/Hyprland-58E1FF?logo=hyprland&logoColor=black)](https://hyprland.org)
[![Release](https://img.shields.io/badge/release-v3.5.1-blue)](../../releases/latest)
[![CI](https://github.com/valentinesowl/hyprwe/actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)

**hyprwe is a Hyprland desktop built with Quickshell for Arch Linux and Ubuntu.**

Pair a theme with your wallpaper, customize shortcuts and save your window layout.
Try the whole desktop in a disposable VM before installing it on your machine.

[Install](#install) · [Try in a VM](#try-in-a-vm) · [Documentation](#documentation)

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="assets/hero.png">
    <img src="assets/demo.webp" alt="hyprwe demo showing theme and wallpaper selection, focus lighting and the command center" width="100%">
  </picture>
  <br>
  <strong><a href="assets/demo.mp4?raw=true">Download demo</a></strong> · 44 s · MP4 · 1080p · <a href="assets/screenshots/README.md">18 screenshots</a> · <a href="assets/hero.png">Void cover</a>
</p>

## Twelve themes

Mist drifts along the focused window in Void. Sunlight catches the edges in Garden.
In Neon, turquoise flows into scarlet. The light follows focus while gaps and
corner radii stay the same across themes.

[![Garden with two Kitty windows](assets/screenshots/garden-desktop.webp)](assets/screenshots/garden-desktop.webp) | [![Neon with the command center open](assets/screenshots/command-center.webp)](assets/screenshots/command-center.webp)
:---: | :---:
Garden · two Kitty windows | Neon · command center

Press **Super+Shift+T** and browse themes with **↑↓**. Use **←→** to try each theme’s
wallpapers. **Enter** applies both choices and **Esc** leaves your desktop unchanged.

[![All 12 hyprwe themes from Void to Paper](assets/themes.png)](assets/screenshots/README.md)

Each theme includes [three original wallpapers](assets/wallpaper-previews/README.md).
Some shots in the [gallery](assets/screenshots/README.md) and [demo](assets/demo.mp4?raw=true)
feature personal wallpapers. The original images are not bundled with hyprwe.
Add your own to `~/.config/hwe/themes/<theme>/wallpapers/` to see them in the picker.

## Why hyprwe

- **Consistent styling** — the Quickshell desktop brings notifications, menus and
  indicators together in a band of fog at the screen edge. One `theme.toml` sets
  the palette and typefaces for the shell, Kitty, the lock screen and more.
- **Named session snapshots** — save and restore applications, workspaces and window geometry
  with `hwe session`.
- **Personal settings that survive updates** — monitors, keybindings, packages and overrides
  live outside the repository and are never silently rewritten.
- **Safe maintenance** — existing configs are backed up, updates use `--ff-only`, and
  `hwe doctor` reports drift without changing the machine.
- **Disposable VM rehearsal** — deploy a branch or your current uncommitted working tree to
  an Arch or Ubuntu VM through libvirt and cloud-init.

## Install

Arch is the primary target. Ubuntu 27.04 is experimental and requires Hyprland 0.57 or newer.

```bash
git clone https://github.com/valentinesowl/hyprwe.git ~/hwe
cd ~/hwe
./bin/hwe install
```

Run the installer from a **TTY** (`Ctrl+Alt+F2`), not from a running graphical session.
Existing configuration files are preserved as `*.hwe-bak.*`. Changes to the login shell,
networking and NVIDIA setup can be opted out.

After installation, log in and press `SUPER + A` for the command center
or `SUPER + /` for the keybinding cheatsheet.

[Installation options, Ubuntu sources, GPU details and rollback →](docs/INSTALL.md)

## Try in a VM

```bash
./bin/hwe doctor vm
./bin/hwe vm up --uncommitted
```

The VM runs the same `hwe install` as a real machine. Your working tree is captured through
a throwaway snapshot: your index, branches and history stay untouched, and nothing needs to
be pushed to GitHub.

For Ubuntu 27.04:

```bash
./bin/build-ubuntu-cloud
HWE_VM_DISTRO=ubuntu ./bin/hwe vm up --uncommitted
```

[VM workflow, image verification and overrides →](docs/VM.md)

## Everyday commands

| Command | What it does |
|---|---|
| `hwe center` | open themes, sessions, health checks, VM rehearsal and desktop tools |
| `hwe theme pick` | preview and apply a theme and wallpaper |
| `hwe demo` | play the terminal animation from the demo in your current theme |
| `hwe session save 1` / `hwe session restore 1` | save or restore a desktop session |
| `hwe update` | pull and reconcile the machine |
| `hwe update --check` | report drift without changing anything |
| `hwe doctor` | check configs, packages, personal layer and session stack |
| `hwe vm ssh` / `hwe vm destroy` | enter or remove the development VM |
| `hwe keys` | show the generated keybinding cheatsheet |

[Full CLI, themes, wallpapers and development reference →](docs/CLI.md)

## Make it yours

Machine-specific settings live in `~/.config/hwe/`, outside the checkout. Custom themes go in
`~/.local/share/hwe/themes/`. Both survive updates and repository replacement.

[Personal layer, monitors, reduced motion and Hyprland modules →](docs/CUSTOMIZATION.md)

## Documentation

| Guide | Contents |
|---|---|
| [Installation and updates](docs/INSTALL.md) | install options, Ubuntu, GPU, rollback, drift detection |
| [Customization](docs/CUSTOMIZATION.md) | personal settings, monitors, Hyprland modules, keybindings |
| [CLI and desktop reference](docs/CLI.md) | commands, sessions, themes, wallpapers, repository layout |
| [Disposable VMs](docs/VM.md) | cloud-init, uncommitted snapshots, image verification |
| [Writing a theme](themes/README.md) | semantic roles, typography, wallpaper styles |
| [Contributing](CONTRIBUTING.md) | development workflow, quality gates and tests |
| [Changelog](CHANGELOG.md) | what changed in each release |

## Status

`v3.5.1` is the current release. Arch with Hyprland 0.57.2 is the verified reference target;
Ubuntu 27.04 remains experimental and has not passed the full release VM matrix — and until
Ubuntu packages Quickshell, it runs without the desktop shell.

The full suite currently covers **889 Python tests and 377 Bats tests**. hyprwe was installed on a clean
Arch machine with an NVIDIA card and is kept current there with `hwe update`; the upgrade from 2.2
was verified in a VM for 3.0.

## License

[GPL-3.0](LICENSE) © 2026 valentinesowl.

Inspired by the author's own AwesomeWM system and by [HyDE](https://github.com/HyDE-Project/HyDE).
