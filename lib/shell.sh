#!/usr/bin/env bash
# lib/shell.sh — `hwe shell`: the desktop shell (config/quickshell/hwe).
#
# One Quickshell config draws the band, tells notifications, shows the levels and
# answers every picker. Hyprland's autostart runs `hwe shell start`; restart it by
# hand after a crash, or to pick up a change the shell's own live reload missed.
#
# Sourced by bin/hwe; relies on the _shell_* helpers in lib/common.sh.

shell_usage() {
    cat >&2 <<EOF
${C_BOLD}hwe shell${C_RESET} — the desktop shell (band, notifications, levels, pickers)

${C_BOLD}Usage:${C_RESET} hwe shell [start|restart|stop|status]

  ${C_CYAN}start${C_RESET}     start it unless it already runs (Hyprland autostart does this)
  ${C_CYAN}restart${C_RESET}   stop and start it again
  ${C_CYAN}stop${C_RESET}      stop it (no band, notifications or pickers until started)
  ${C_CYAN}status${C_RESET}    print running / stopped
EOF
}

shell_main() {
    case "${1:-status}" in
        start)   shell_start ;;
        restart) shell_stop; shell_start ;;
        stop)    shell_stop ;;
        status)
            if _shell_running; then echo running; else echo stopped; return 1; fi ;;
        help|-h|--help) shell_usage ;;
        *) err "unknown shell action: $1"; shell_usage; return 1 ;;
    esac
}

# The programs the shell replaced (HWE before the shell). The packages may still be
# installed — and mako is D-Bus activated: one notify-send while the shell is down
# starts it, and it then holds the notification name the shell needs. So they go
# first, every time the shell starts.
HWE_SHELL_RETIRED="waybar mako swayosd-server"

shell_start() {
    need quickshell quickshell || return 1
    _shell_running && { ok "the desktop shell is running"; return 0; }
    local p
    for p in $HWE_SHELL_RETIRED; do
        # `if`, not `&&`: a loop ending on a failed pkill (nothing to stop) would
        # carry that status out, and under set -e the start would end right here.
        if pkill -x "$p" 2>/dev/null; then info "stopped $p (the shell replaces it)"; fi
    done
    # -n: never a second instance of this config; -d: detached from the caller.
    _shell_qs -n -d >/dev/null 2>&1 || { err "quickshell did not start"; return 1; }
    local _i
    for _i in $(seq 1 25); do
        _shell_running && { ok "the desktop shell started"; return 0; }
        sleep 0.2
    done
    err "the desktop shell did not come up — see: quickshell log -c hwe"
    return 1
}

# Start the shell when a session is there to show it and the shell is not up —
# the theme step and `hwe update` both end here. From a TTY or ssh without
# WAYLAND_DISPLAY there is nothing to draw on; the next login's autostart starts
# it. Never fails the caller.
shell_ensure() {
    command -v quickshell >/dev/null 2>&1 || return 0
    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" && -n "${WAYLAND_DISPLAY:-}" ]] || return 0
    _shell_running && return 0
    shell_start || true
}

shell_stop() {
    command -v quickshell >/dev/null 2>&1 || return 0
    _shell_qs kill >/dev/null 2>&1 || true
    local _i
    for _i in $(seq 1 25); do
        _shell_running || { info "the desktop shell stopped"; return 0; }
        sleep 0.2
    done
    warn "the desktop shell is still running"
    return 1
}
