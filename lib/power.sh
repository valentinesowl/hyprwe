#!/usr/bin/env bash
# lib/power.sh — `hwe power`: the session menu (lock/logout/suspend/reboot/shutdown),
# in the desktop shell's picker.
#
# Sourced by bin/hwe; relies on lib/common.sh helpers.

power_main() {
    case "${1:-}" in
        help|-h|--help)
            printf 'usage: hwe power\n  Session menu (lock/logout/suspend/reboot/shutdown) in the shell picker.\n' >&2
            return 0 ;;
    esac
    local -a opts=("Lock" "Logout" "Suspend" "Reboot" "Shutdown")
    local choice
    choice="$(printf '%s\n' "${opts[@]}" | pick --prompt "Session")" || return 0
    case "$choice" in
        Lock)     hyprlock ;;
        Suspend)  systemctl suspend ;;
        Logout|Reboot|Shutdown)
            _power_confirm "$choice" || { info "$choice cancelled"; return 0; }
            case "$choice" in
                Logout)   _power_logout ;;
                Reboot)   systemctl reboot ;;
                Shutdown) systemctl poweroff ;;
            esac
            ;;
        *) return 0 ;;
    esac
}

# Cancel is first and chosen by default; closing the picker is cancelling too.
_power_confirm() {
    local action="$1" choice
    choice="$(printf 'Cancel\nConfirm %s\n' "$action" \
        | pick --prompt "Session" --mesg "$action?" --warn --selected 0)" || return 1
    [[ "$choice" == "Confirm $action" ]]
}

# Leave the session cleanly: prefer uwsm (tears down the systemd user session)
# when it launched us; else Hyprland's own dispatcher.
_power_logout() {
    if command -v uwsm >/dev/null 2>&1 && uwsm check is-active >/dev/null 2>&1; then
        uwsm stop
    else
        hyprctl dispatch 'hl.dsp.exit()'
    fi
}
