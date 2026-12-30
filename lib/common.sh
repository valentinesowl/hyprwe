#!/usr/bin/env bash
# lib/common.sh — shared helpers for the HWE toolchain.
# Sourced by bin/hwe and the lib/*.sh modules. Never executed directly.

# --- Colours (respect NO_COLOR and non-tty) -------------------------------
if [[ -t 2 && -z "${NO_COLOR:-}" ]]; then
    C_RESET=$'\e[0m'; C_DIM=$'\e[2m'; C_BOLD=$'\e[1m'
    C_RED=$'\e[31m'; C_GREEN=$'\e[32m'; C_YELLOW=$'\e[33m'
    C_BLUE=$'\e[34m'; C_CYAN=$'\e[36m'
else
    C_RESET=''; C_DIM=''; C_BOLD=''
    C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''; C_CYAN=''
fi

log()   { printf '%s\n' "${C_CYAN}::${C_RESET} $*" >&2; }
info()  { printf '%s\n' "${C_BLUE}  ->${C_RESET} $*" >&2; }
ok()    { printf '%s\n' "${C_GREEN}  ok${C_RESET} $*" >&2; }
warn()  { printf '%s\n' "${C_YELLOW}warn${C_RESET} $*" >&2; }
err()   { printf '%s\n' "${C_RED}fail${C_RESET} $*" >&2; }
die()   { err "$*"; exit 1; }

# Best-effort graphical feedback, told on the desktop shell's line (its notification
# server). Never use Hyprland's built-in popup: its translucent rectangle obscures the
# UI. A missing notification server is normal for CLI use and never changes the rc.
notify() {
    local level="${1:-info}" title="${2:-HWE}" body="${3:-}"
    local urgency=normal timeout=4000
    case "$level" in
        info) urgency=low; timeout=3000 ;;
        success) ;;
        warning) timeout=6000 ;;
        error) urgency=critical; timeout=8000 ;;
        *) level=info; urgency=low; timeout=3000 ;;
    esac
    command -v notify-send >/dev/null 2>&1 || return 0
    notify-send --app-name=HWE --urgency="$urgency" --expire-time="$timeout" \
        --hint="string:category:hwe-$level" "$title" "$body" >/dev/null 2>&1 || true
    return 0
}

# --- The desktop shell ----------------------------------------------------
# config/quickshell/hwe (deployed into ~/.config/quickshell) is HWE's band,
# notifications, levels, launcher and every picker. quickshell finds it by name;
# QS_CONFIG_PATH — a developer's or a test's copy of the shell — wins when set.
_shell_qs() {
    if [[ -n "${QS_CONFIG_PATH:-}" ]]; then
        quickshell "$@"
    else
        QS_CONFIG_NAME=hwe quickshell "$@"
    fi
}
_shell_ipc() { _shell_qs ipc call "$@"; }
_shell_running() {
    command -v quickshell >/dev/null 2>&1 && _shell_ipc picker ping >/dev/null 2>&1
}

# Ask the user to choose in the shell's picker (scripts/pick.py lists the options).
# Rows on stdin; prints the answer. 1 = cancelled, 2 = the shell is not running.
# The key that opened a picker, pressed again, closes it — the shell does that.
pick() {
    python3 -I "$HWE_ROOT/scripts/pick.py" "$@"
}

# Ask a yes/no question (default No). Auto-yes when HWE_ASSUME_YES=1.
confirm() {
    local prompt="${1:-Proceed?}"
    if [[ "${HWE_ASSUME_YES:-0}" == 1 ]]; then return 0; fi
    local reply
    read -r -p "${C_YELLOW}??${C_RESET} ${prompt} [y/N] " reply
    [[ "$reply" =~ ^[Yy]$ ]]
}

# Require a command to exist, else fail with an install hint. The second argument
# is the package's ARCH name; need translates it for the running distro and picks
# the right install command, so a missing tool on Ubuntu no longer suggests a
# pacman line for a package under its Arch name (see lib/distro.sh).
need() {
    local cmd="$1" pkg="${2:-}"
    command -v "$cmd" >/dev/null 2>&1 && return 0
    err "missing required command: ${C_BOLD}${cmd}${C_RESET}"
    if [[ -n "$pkg" ]]; then
        local -a local_pkgs=()
        mapfile -t local_pkgs < <(printf '%s\n' "$pkg" | _pm_translate)
        [[ ${#local_pkgs[@]} -gt 0 ]] && info "install: $(_pm_install_hint "${local_pkgs[@]}")"
    fi
    return 1
}

# Run a command, echoing it first (for transparency of privileged ops).
run() {
    info "${C_DIM}\$ $*${C_RESET}"
    "$@"
}

# --- Paths ----------------------------------------------------------------
# HWE_ROOT is exported by bin/hwe before sourcing this file.
: "${HWE_ROOT:?HWE_ROOT must be set}"
# shellcheck disable=SC2034  # read by the sourced lib/*.sh modules (wall, vm)
HWE_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/hwe"

# Which distribution this is, and the _pm_* verbs for driving its package
# manager. Sourced here so HWE_DISTRO is set for every module.
# shellcheck source=lib/distro.sh
source "$HWE_ROOT/lib/distro.sh"
# shellcheck source=lib/hyprland.sh
source "$HWE_ROOT/lib/hyprland.sh"

# --- The personal layer ---------------------------------------------------
# ~/.config/hwe/ holds what is YOURS rather than HWE's: the settings that differ
# per machine and per person — displays, keybinds, extra packages. It sits
# OUTSIDE the checkout on purpose. The repo is deployed by symlink, so a tweak
# made in place would be a change to a tracked file, and `hwe update`'s fast-forward pull refuses to run on a dirty tree — personalising
# the machine would cost you the ability to update it. Here, neither can happen:
# `git status` stays clean, a pull can never conflict, and replacing the clone
# does not take your settings with it.
#
# The files (skeletons in provision/userlayer/, copied once by the install):
#   hypr.lua            required last by hyprland.lua — displays, input, binds
#   packages.lst        extra packages for this machine (pacman)
#   packages-aur.lst    same, from the AUR
#
# Overridable like the theme roots, so the tests can exercise the layer without
# writing into the live ~/.config of whoever runs them.
: "${HWE_USER_CONFIG:=${XDG_CONFIG_HOME:-$HOME/.config}/hwe}"

HWE_STATE_FILE="${HWE_STATE_FILE:-$HWE_USER_CONFIG/settings.conf}"

_hwe_state_get() {
    local key="$1" k value
    [[ "$key" =~ ^[a-z_]+$ && -f "$HWE_STATE_FILE" ]] || return 1
    while IFS='=' read -r k value; do
        [[ "$k" == "$key" ]] || continue
        [[ "$value" =~ ^[a-z0-9_.-]+$ ]] || return 1
        printf '%s\n' "$value"
        return 0
    done < "$HWE_STATE_FILE"
    return 1
}

_hwe_state_set() {
    local key="$1" value="$2" tmp input=/dev/null
    [[ "$key" =~ ^[a-z_]+$ && "$value" =~ ^[a-z0-9_.-]+$ ]] || return 1
    mkdir -p "$HWE_USER_CONFIG"
    [[ -f "$HWE_STATE_FILE" ]] && input="$HWE_STATE_FILE"
    tmp="$(mktemp "$HWE_USER_CONFIG/.settings.XXXXXX")"
    awk -v key="$key" -v value="$value" '
        BEGIN { found = 0 }
        index($0, key "=") == 1 { if (!found) print key "=" value; found = 1; next }
        { print }
        END { if (!found) print key "=" value }
    ' "$input" > "$tmp" || {
        rm -f "$tmp"
        return 1
    }
    chmod 600 "$tmp"
    mv -f "$tmp" "$HWE_STATE_FILE"
}

# Track the exact backup beside each managed destination. Preserve the link
# itself, including relative and dangling links. Never follow it during backup.
_hwe_link_record() {
    local key
    key="$(printf '%s' "$1" | sha256sum)" || return 1
    printf '%s/hwe/links/%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}" "${key%% *}"
}

_hwe_link() (
    local src="$1" dst="$2" tmp record backup="" id=none
    [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]] && return 0
    record="$(_hwe_link_record "$dst")" || return 1
    mkdir -p "${dst%/*}" "${record%/*}" || return 1
    tmp="$(mktemp -d "${dst%/*}/.hwe-link.XXXXXXXX")" || return 1
    trap 'rm -f -- "$tmp/link"; rmdir "$tmp"' EXIT
    ln -sT -- "$src" "$tmp/link" || return 1
    if [[ -e "$dst" || -L "$dst" ]]; then
        id="${tmp##*.}"
        backup="$dst.hwe-bak.$id"
        [[ ! -e "$backup" && ! -L "$backup" ]] || return 1
        mv -T -- "$dst" "$backup" || return 1
        warn "backed up $dst to $backup"
    fi
    if ! mv -T -- "$tmp/link" "$dst" || ! printf '%s\n' "$id" > "$record"; then
        if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then rm -f -- "$dst"; fi
        if [[ -n "$backup" ]]; then mv -T -- "$backup" "$dst" || err "restore $dst from $backup"; fi
        return 1
    fi
    info "linked $dst"
)

_hwe_unlink() {
    local src="$1" dst="$2" record id backup=""
    [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]] || return 0
    record="$(_hwe_link_record "$dst")" || return 1
    if [[ -f "$record" ]]; then
        read -r id < "$record" || return 1
        [[ "$id" =~ ^[[:alnum:]]+$ ]] || return 1
        if [[ "$id" != none ]]; then
            backup="$dst.hwe-bak.$id"
            [[ -e "$backup" || -L "$backup" ]] || { err "missing backup $backup"; return 1; }
        fi
    else
        # Older installs only used PID suffixes. Never guess between backups.
        local -a legacy=("$dst".hwe-bak.[0-9]*)
        if (( ${#legacy[@]} > 1 )); then
            err "several legacy backups for $dst — choose one manually"
            return 1
        elif (( ${#legacy[@]} == 1 )) && [[ "${legacy[0]##*.}" =~ ^[0-9]+$ ]]; then
            backup="${legacy[0]}"
        fi
    fi
    rm -f -- "$dst" || return 1
    if [[ -n "$backup" ]]; then
        mv -T -- "$backup" "$dst" || { err "restore $dst from $backup"; return 1; }
        info "restored $dst"
    fi
    rm -f -- "$record"
}

_hwe_color_scheme() {
    local src="$HWE_ROOT/config/color-schemes/HWE.colors"
    [[ -f "$src" || "$1" == _hwe_unlink ]] || return 0
    "$1" "$src" "${XDG_DATA_HOME:-$HOME/.local/share}/color-schemes/HWE.colors"
}

# --- Themes ---------------------------------------------------------------
# Themes live in two roots: the ones HWE ships (repo themes/, tracked by git) and
# your own (XDG data dir). Keeping yours OUT of the repo is the point: nothing
# you write shows up in `git status`, collides on `git pull`, or disappears when
# the checkout is replaced. Same anatomy in both — a directory holding theme.toml.
: "${HWE_THEMES:=$HWE_ROOT/themes}"
: "${HWE_THEMES_USER:=${XDG_DATA_HOME:-$HOME/.local/share}/hwe/themes}"
# The applied theme is remembered by NAME, so it resolves through either root.
# The marker lives in the user layer (~/.config/hwe/themes/ holds per-theme user
# state), NOT in the checkout: replacing the clone is advertised as safe for
# your settings, and losing the marker made `hwe update` skip its re-apply,
# leaving the fresh clone's generated configs unbuilt.
: "${HWE_THEME_CURRENT:=$HWE_USER_CONFIG/themes/.current}"

# Read the applied theme's name (empty if none). Installs that predate 1.3.2
# kept the marker inside the checkout ($HWE_THEMES/.current); the first read
# migrates it — copy, not move: a read should not delete files, and the stale
# original is inert once the new marker exists.
_theme_current() {
    if [[ ! -f "$HWE_THEME_CURRENT" && -f "$HWE_THEMES/.current" ]]; then
        if [[ "${1:-}" == peek ]]; then cat "$HWE_THEMES/.current" 2>/dev/null || true; return; fi
        mkdir -p "$(dirname "$HWE_THEME_CURRENT")" 2>/dev/null || true
        cp "$HWE_THEMES/.current" "$HWE_THEME_CURRENT" 2>/dev/null || true
    fi
    cat "$HWE_THEME_CURRENT" 2>/dev/null || true
}

# Theme roots, in precedence order: yours first, so a theme of your own shadows a
# shipped one of the same name (that is how you retune `frost` without editing
# the repo). `theme list` marks which is which.
_theme_roots() {
    printf '%s\n' "$HWE_THEMES_USER" "$HWE_THEMES"
}

# A theme name addresses a directory, so it must BE a plain directory name: no
# slash (path traversal out of the roots), no leading dot (the roots' own state,
# e.g. .current), no leading dash (an option to the commands we hand it to).
_theme_name_ok() {
    [[ "${1:-}" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]
}

# Resolve a theme name to its directory, honouring root precedence. Prints the
# path; returns 1 if the name is malformed or no root holds such a theme.
_theme_dir() {
    local name="${1:-}" root
    _theme_name_ok "$name" || return 1
    while IFS= read -r root; do
        [[ -f "$root/$name/theme.toml" ]] && { printf '%s\n' "$root/$name"; return 0; }
    done < <(_theme_roots)
    return 1
}
