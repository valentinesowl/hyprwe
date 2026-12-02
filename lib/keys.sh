#!/usr/bin/env bash
# lib/keys.sh — `hwe keys`: a read-only keybind cheatsheet (SUPER+/).
# Reads the binds registered by the running compositor, including personal ones.

keys_main() {
    case "${1:-}" in
        help|-h|--help)
            printf 'usage: hwe keys\n  Keybind cheatsheet in the shell picker (SUPER+/).\n' >&2
            return 0 ;;
    esac
    need python3 || return 1
    command -v hyprctl >/dev/null 2>&1 || { err "hyprctl not found — start Hyprland first"; return 1; }

    local binds
    binds="$(hyprctl binds -j)" || { err "could not read binds from the running Hyprland session"; return 1; }
    printf '%s\n' "$binds" | _keys_render | pick --look keys --no-input >/dev/null || true
    return 0
}

_keys_render() {
    python3 "$HWE_ROOT/scripts/keybinds.py"
}
