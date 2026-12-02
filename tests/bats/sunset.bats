#!/usr/bin/env bats
# lib/sunset.sh — `hwe sunset`, the night-light toggle.
#
# The daemon itself (hyprsunset, the colour matrix) is out of scope; what IS
# testable anywhere is the dispatch, the toggle's direction, and the status the
# band's moon reads: on/off while the binary exists, NOTHING on stdout where it
# does not (that emptiness is what hides the moon on Ubuntu's archive path —
# assert it, or a refactor could print a word the band would show).

bats_require_minimum_version 1.5.0

setup() {
    load 'helper'
    hwe_setup
    export HWE_REPO_ROOT="$HWE_ROOT"
}

# Subshell for the usual reason (common.sh's `run` shadows bats'). The process
# seams are overridden: FAKE_AVAILABLE/FAKE_RUNNING pick the world, and on/off
# print markers instead of touching processes.
hwe_sunset() {
    bash -c '
        set -euo pipefail
        HWE_ROOT="$HWE_REPO_ROOT"
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/lib/sunset.sh"
        _sunset_available() { [[ "${FAKE_AVAILABLE:-1}" == 1 ]]; }
        _sunset_running()   { [[ "${FAKE_RUNNING:-0}" == 1 ]]; }
        fn="$1"; shift
        "$fn" "$@"
    ' _ "$@"
}

@test "status prints off when the daemon is not running" {
    FAKE_RUNNING=0 run hwe_sunset _sunset_status
    assert_success
    assert_output "off"
}

@test "status prints on when it is" {
    FAKE_RUNNING=1 run hwe_sunset _sunset_status
    assert_success
    assert_output "on"
}

@test "status fails plainly when hyprsunset is not installed" {
    FAKE_AVAILABLE=0 run --separate-stderr hwe_sunset _sunset_status
    assert_failure
    [[ "$stderr" == *"not installed"* ]]
}

@test "status is a single word the band reads" {
    FAKE_RUNNING=1 run --separate-stderr hwe_sunset _sunset_status
    assert_success
    assert_output "on"
    FAKE_RUNNING=0 run --separate-stderr hwe_sunset _sunset_status
    assert_success
    assert_output "off"
}

@test "without the binary nothing reaches stdout — that is what hides the moon" {
    FAKE_AVAILABLE=0 run --separate-stderr hwe_sunset _sunset_status
    assert_failure
    assert_output ""
}

@test "bare sunset toggles away from the current state" {
    # Marker overrides ride on the same subshell trick, appended after the file.
    toggle() {
        bash -c '
            set -euo pipefail
            HWE_ROOT="$HWE_REPO_ROOT"
            source "$HWE_ROOT/lib/common.sh"
            source "$HWE_ROOT/lib/sunset.sh"
            _sunset_running() { [[ "${FAKE_RUNNING:-0}" == 1 ]]; }
            _sunset_on()  { echo "marker:on"; }
            _sunset_off() { echo "marker:off"; }
            sunset_main
        '
    }
    FAKE_RUNNING=0 run toggle
    assert_output "marker:on"
    FAKE_RUNNING=1 run toggle
    assert_output "marker:off"
}

@test "sunset names an unknown action rather than silently toggling" {
    run --separate-stderr "$HWE_ROOT/bin/hwe" sunset frobnicate
    assert_failure
    [[ "$stderr" == *"unknown sunset action: frobnicate"* ]]
}

