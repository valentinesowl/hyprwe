#!/usr/bin/env bash
# lib/sunset.sh — `hwe sunset`: the night light (hyprsunset).
#
#   hwe sunset          toggle it
#   hwe sunset on       start the daemon (it walks its time profiles from there)
#   hwe sunset off      stop it (the compositor drops the tint instantly)
#   hwe sunset status   print on|off (the band's moon reads it)
#
# The toggle is start/kill on purpose, not IPC: when hyprsunset dies the
# compositor resets the colour matrix (instant normal screen), and a fresh
# start re-reads the schedule and applies what belongs NOW. `hyprctl
# hyprsunset identity` would instead stick until the next profile boundary —
# an off switch that quietly cancels the evening it was supposed to resume.
#
# The schedule lives in ~/.config/hwe/hyprsunset.conf (personal layer;
# bridged to ~/.config/hypr/hyprsunset.conf, the only path hyprsunset reads).
#
# Sourced by bin/hwe; relies on lib/common.sh helpers.

sunset_main() {
    case "${1:-toggle}" in
        toggle) ;;
        on)  _sunset_on;  return ;;
        off) _sunset_off; return ;;
        status)
            _sunset_status
            return
            ;;
        help | -h | --help)
            printf 'usage: hwe sunset [toggle|on|off|status]\n  toggle  turn the night light on/off (default; a click on the band'"'"'s moon)\n  on      start hyprsunset (schedule: ~/.config/hwe/hyprsunset.conf)\n  off     stop it — the screen returns to normal at once\n  status  print on|off\n' >&2
            return 0
            ;;
        *) err "unknown sunset action: ${1}"; printf 'usage: hwe sunset [toggle|on|off|status]\n' >&2; return 1 ;;
    esac

    if _sunset_running; then _sunset_off; else _sunset_on; fi
}

_sunset_running() { pgrep -x hyprsunset >/dev/null 2>&1; }
_sunset_available() { command -v hyprsunset >/dev/null 2>&1; }

_sunset_on() {
    need hyprsunset hyprsunset || return 1
    _sunset_running && { info "night light is already on"; return 0; }
    # setsid: detach from this shell so a keybind/band click returns at once and
    # the daemon survives the caller.
    (setsid hyprsunset >/dev/null 2>&1 &)
    ok "night light on (schedule: ~/.config/hwe/hyprsunset.conf)"
    notify success "Night light ON" "Click the moon in the band to turn it off"
}

_sunset_off() {
    _sunset_running || { info "night light is already off"; return 0; }
    # Undo the tint by IPC before the kill: whether the compositor resets the
    # colour matrix when its client dies varies across versions, and a dead
    # daemon can otherwise leave the screen warm with nothing left to ask.
    if command -v hyprctl >/dev/null 2>&1; then
        hyprctl hyprsunset identity >/dev/null 2>&1 || true
    fi
    pkill -x hyprsunset || true
    # Now WAIT for it to die: the band re-reads the status the moment the
    # toggle returns, and a still-dying process reads as "on" — the moon
    # then lies for a full poll interval.
    local _i
    for _i in $(seq 1 40); do
        _sunset_running || break
        sleep 0.05
    done
    _sunset_running && {
        err "hyprsunset did not stop"
        notify error "Night light error" "hyprsunset did not stop · run 'hwe doctor'"
        return 1
    }
    ok "night light off"
    notify success "Night light OFF" "The normal colour profile is restored"
}

# No hyprsunset binary → nothing on stdout, which hides the band's moon
# (Ubuntu's archive does not carry hyprsunset; the PPA does).
_sunset_status() {
    if ! _sunset_available; then
        info "hyprsunset is not installed"
        return 1
    fi
    if _sunset_running; then echo on; else echo off; fi
}
