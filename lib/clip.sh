#!/usr/bin/env bash
# lib/clip.sh — `hwe clip`: clipboard-history picker (SUPER+C).
#
# History is captured by the `wl-paste --watch cliphist store` autostart lines;
# this just shows it in the shell picker and copies the pick back.
#
# Images in the history are shown as pictures: each is decoded once into a private
# cache (one file per cliphist id) and handed to the picker after the row, the way
# wallpapers are. The cache follows the history: files of entries that are gone are
# removed on every open, and `hwe clip wipe` removes it all.
#
# Sourced by bin/hwe; relies on lib/common.sh helpers.

_clip_cache() { printf '%s/hwe/clip' "${XDG_CACHE_HOME:-$HOME/.cache}"; }

# cliphist list on stdin → the same rows, an image row with `\x1f<file>` appended
_clip_rows() {
    local cache line rest ext file
    cache="$(_clip_cache)"
    mkdir -p "$cache" && chmod 700 "$cache"
    local -A keep=()
    while IFS= read -r line; do
        rest="${line#*$'\t'}"
        if [[ "$rest" =~ ^\[\[\ binary\ data\ .+\ (png|jpeg|jpg|gif|webp|bmp)\ [0-9]+x[0-9]+\ \]\]$ ]]; then
            ext="${BASH_REMATCH[1]}"
            file="$cache/${line%%$'\t'*}.$ext"
            if [[ ! -s "$file" ]] && ! printf '%s\n' "$line" | cliphist decode > "$file" 2>/dev/null; then
                rm -f "$file"
            fi
            if [[ -s "$file" ]]; then
                keep["$file"]=1
                printf '%s\x1f%s\n' "$line" "$file"
                continue
            fi
        fi
        printf '%s\n' "$line"
    done
    for file in "$cache"/*; do
        [[ -e "$file" && -z "${keep[$file]:-}" ]] && rm -f "$file"
    done
    return 0
}

_CLIP_KEYS="enter copy  ·  del forget  ·  shift+del clear all"

# The history in the picker, until something is copied or it is closed. Del forgets
# the chosen entry and the list comes back on the next one; Shift+Del asks once, then
# clears everything (and the picture cache).
_clip_show() {
    local list chosen rc selected=0
    while true; do
        list="$(cliphist list)"
        # Capture the pick, THEN copy. Piping the picker straight into wl-copy
        # meant cancelling (Esc: nothing printed) still ran wl-copy with empty
        # stdin, wiping the current clipboard. An empty or cancelled pick now
        # leaves the clipboard as it is.
        rc=0
        chosen="$({ [[ -z "$list" ]] || printf '%s\n' "$list"; } | _clip_rows \
            | pick --prompt "Clipboard" --look clip --deletable --selected "$selected" --mesg "$_CLIP_KEYS")" || rc=$?
        case "$rc" in
            0)
                [[ -n "$chosen" ]] || return 0
                printf '%s\n' "$chosen" | cliphist decode | wl-copy
                return 0
                ;;
            10)
                [[ -n "$chosen" ]] || return 0
                # the next entry takes the forgotten one's place, and the choice stays there
                selected="$(printf '%s\n' "$list" | grep -nFx -- "$chosen" | head -n1 | cut -d: -f1)"
                selected=$(( ${selected:-1} - 1 ))
                printf '%s\n' "$chosen" | cliphist delete
                ;;
            11)
                _clip_confirm_clear "$(printf '%s\n' "$list" | grep -c .)" && { _clip_wipe; return 0; }
                ;;
            *) return 0 ;;
        esac
    done
}

# Cancel first and chosen: clearing everything is never one stray Enter away.
_clip_confirm_clear() {
    local choice
    choice="$(printf 'Cancel\nClear everything\n' \
        | pick --index --selected 0 --warn --prompt "Clipboard" \
            --mesg "Clear the whole clipboard history · ${1:-all} entries · this cannot be undone")" || return 1
    [[ "$choice" == 1 ]]
}

_clip_wipe() {
    cliphist wipe && rm -rf "$(_clip_cache)"
}

clip_main() {
    case "${1:-show}" in
        show)
            need cliphist cliphist || return 1
            need wl-copy wl-clipboard || return 1
            _clip_show
            ;;
        wipe)
            need cliphist cliphist || return 1
            _clip_wipe && info "clipboard history cleared"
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
