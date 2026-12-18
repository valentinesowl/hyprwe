#!/usr/bin/env bats
# provision/guest-install.sh — the login screen on bare metal. The VM logs in by itself
# on tty1, so nothing else runs this path before a real machine does.

bats_require_minimum_version 1.5.0

setup() {
    load 'helper'
    hwe_setup
    export UNITS="$BATS_TEST_TMPDIR/units" FAKE_ROOT="$BATS_TEST_TMPDIR/repo"
    export HOME="$BATS_TEST_TMPDIR/home" XDG_CONFIG_HOME="$BATS_TEST_TMPDIR/home/.config"
    unset HWE_USER_CONFIG HWE_STATE_FILE HWE_UNATTENDED
    mkdir -p "$UNITS" "$FAKE_ROOT/bin" "$XDG_CONFIG_HOME"
    printf '#!/bin/sh\nexit 0\n' > "$FAKE_ROOT/bin/hwe"; chmod +x "$FAKE_ROOT/bin/hwe"
}

login_fn() {
    run bash -c '
        set -euo pipefail
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/provision/guest-install.sh"
        HWE_ROOT="$FAKE_ROOT"                    # `hwe theme sddm` must not reach this machine
        HWE_DM_ALIAS="$UNITS/display-manager.service"
        systemd-detect-virt() { return 1; }
        sddm() { :; }
        # what systemd answers about a unit that does not exist
        systemctl() { echo not-found; return 4; }
        run() { echo "RUN $*"; }
        "$1"
        echo "state=$(_hwe_state_get login_screen)"
    ' _ "$1"
}
setup_login() { login_fn _setup_login; }
update_login() { login_fn _update_login_screen; }

@test "SDDM is enabled on a machine without a display manager" {
    setup_login
    assert_success
    assert_output --partial "RUN sudo systemctl enable sddm.service"
    refute_output --partial "another display manager"
}

@test "SDDM is enabled again on a machine that already uses it" {
    touch "$UNITS/sddm.service"; ln -s sddm.service "$UNITS/display-manager.service"
    setup_login
    assert_success
    assert_output --partial "RUN sudo systemctl enable sddm.service"
}

@test "another display manager is left alone and named" {
    touch "$UNITS/gdm.service"; ln -s gdm.service "$UNITS/display-manager.service"
    setup_login
    assert_success
    assert_output --partial "already enabled (gdm.service)"
    refute_output --partial "RUN sudo systemctl enable"
}

@test "update enables SDDM on a machine left without a login screen, once" {
    update_login
    assert_success
    assert_output --partial "RUN sudo systemctl enable sddm.service"
    assert_output --partial "state=sddm"
    # disabled on purpose afterwards: the next update leaves it alone
    update_login
    assert_success
    refute_output --partial "RUN"
}

@test "update asks for nothing where a login screen already works" {
    local dm
    for dm in sddm gdm; do
        rm -rf "$XDG_CONFIG_HOME/hwe"
        touch "$UNITS/$dm.service"; ln -sfn "$dm.service" "$UNITS/display-manager.service"
        update_login
        assert_success
        refute_output --partial "RUN"
    done
    assert_output --partial "state=other"
}
