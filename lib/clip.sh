#!/usr/bin/env bash
# lib/clip.sh — `hwe clip`: clipboard-history picker (SUPER+C).
#
# History is captured by the `wl-paste --watch cliphist store` autostart lines;
# this just shows it in the shell picker and copies the pick back.
#
# Sourced by bin/hwe; relies on lib/common.sh helpers.

clip_main() {
    case "${1:-show}" in
        show)
            need cliphist cliphist || return 1
            need wl-copy wl-clipboard || return 1
            # Capture the pick, THEN copy. Piping the picker straight into wl-copy
            # meant cancelling (Esc: nothing printed) still ran wl-copy with empty
            # stdin, wiping the current clipboard. An empty or cancelled pick now
            # leaves the clipboard as it is.
            local chosen
            chosen="$(cliphist list | pick --prompt "Clipboard" --look clip)" || return 0
            [[ -n "$chosen" ]] || return 0
            printf '%s\n' "$chosen" | cliphist decode | wl-copy
            ;;
        wipe)
            need cliphist cliphist || return 1
            cliphist wipe && info "clipboard history cleared"
            ;;
        help|-h|--help)
            printf 'usage: hwe clip [show|wipe]\n  show  clipboard-history picker (SUPER+C)\n  wipe  clear the stored history\n' >&2
            ;;
        *)
            err "unknown clip action: ${1}"
            printf 'usage: hwe clip [show|wipe]\n' >&2
            return 1
            ;;
    esac
}
