#!/usr/bin/env bats
# provision/guest-install.sh — the NVIDIA setup logic.
#
# The install itself touches packages and the boot chain, so it lives in the VM,
# not here. But the two decisions that decide whether a stranger's NVIDIA machine
# boots — which driver package, and how MODULES gets edited — are pure functions,
# and pure functions we can pin without any NVIDIA hardware or root. That is the
# whole point of factoring them out: the untestable path gets a tested core.

bats_require_minimum_version 1.5.0

setup() {
    load 'helper'
    hwe_setup
}

# Sourcing guest-install.sh with HWE_ROOT already set skips its bootstrap block
# and (via the BASH_SOURCE guard) never runs install_main — we just get the
# function definitions. The pure functions below use only case/grep/sed.
load_install() {
    source "$HWE_ROOT/provision/guest-install.sh"
}

# --- driver selection ------------------------------------------------------

@test "Turing and newer codenames select the open kernel modules" {
    load_install
    for cn in TU116 GA104 AD102 GH100 GB202; do
        run _nvidia_driver_for_codename "$cn"
        assert_success
        assert_output "nvidia-open-dkms"
    done
}

@test "older codenames name the last driver that supports them" {
    load_install
    local row
    for row in GV100:580 GP104:580 GM206:580 GK110:470 GF119:390; do
        run _nvidia_driver_for_codename "${row%:*}"
        assert_success
        assert_output "nvidia-${row#*:}xx-dkms"
    done
}

@test "codename matching is case-insensitive" {
    load_install
    run _nvidia_driver_for_codename "ga104"
    assert_success
    assert_output "nvidia-open-dkms"
}

@test "an unknown or blank codename is taken for a new card, non-zero status" {
    load_install
    run _nvidia_driver_for_codename ""
    assert_failure
    assert_output "nvidia-open-dkms"
    run _nvidia_driver_for_codename "XX999"
    assert_failure
    assert_output "nvidia-open-dkms"
}

# _setup_nvidia on a stand-in bare-metal Arch; the arguments are extra bash lines
setup_nvidia() {
    run bash -c '
        set -euo pipefail
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/provision/guest-install.sh"
        systemd-detect-virt() { return 1; }
        _nvidia_gpu_present() { return 0; }
        _distro_family()      { echo pacman; }
        _installed_kernels()  { echo linux; }
        _pacman_retry()       { echo "INSTALL $*"; }
        _install_nvidia_pacman_hook() { :; }
        cp()                  { printf "MODULES=()\n" > "${@: -1}"; }
        confirm()             { return 0; }
        pacman()              { return 0; }
        run()                 { if [[ "$1" == sudo && "$2" == tee ]]; then cat >/dev/null; fi; echo "RUN $*"; }
        '"$1"'
        _setup_nvidia
        echo "failed=${HWE_INITRAMFS_FAILED:-0}"
    '
}

@test "a driver that is not in the repositories does not end the install" {
    setup_nvidia '_nvidia_codename() { echo GP104; }; pacman() { return 1; }'
    assert_success
    assert_output --partial "nvidia-580xx-dkms"
    assert_output --partial "nouveau"
    refute_output --partial "INSTALL"
}

@test "a failed initramfs is never reported as configured" {
    setup_nvidia '_nvidia_codename() { echo AD103; }; run() { [[ "$*" != "sudo mkinitcpio -P" ]]; }'
    assert_success
    assert_output --partial "mkinitcpio -P failed"
    refute_output --partial "NVIDIA configured"
    assert_output --partial "failed=1"
}

@test "a rebuilt initramfs is reported as configured" {
    setup_nvidia '_nvidia_codename() { echo AD103; }'
    assert_success
    assert_output --partial "INSTALL -S --needed nvidia-open-dkms"
    assert_output --partial "NVIDIA configured (nvidia-open-dkms)"
    assert_output --partial "failed=0"
}

# --- mkinitcpio MODULES edit ----------------------------------------------

@test "modules are added to an empty MODULES line" {
    load_install
    local f="$BATS_TEST_TMPDIR/mkinitcpio.conf"
    printf 'MODULES=()\nHOOKS=(base udev)\n' > "$f"
    run _mkinitcpio_add_nvidia_modules "$f"
    assert_success
    run grep -E '^MODULES=\(.*nvidia nvidia_modeset nvidia_uvm nvidia_drm.*\)$' "$f"
    assert_success
    # HOOKS and everything else is left alone.
    run grep -qx 'HOOKS=(base udev)' "$f"
    assert_success
}

@test "existing modules are preserved" {
    load_install
    local f="$BATS_TEST_TMPDIR/mkinitcpio.conf"
    printf 'MODULES=(ext4 foo)\n' > "$f"
    _mkinitcpio_add_nvidia_modules "$f"
    run grep -q 'MODULES=(ext4 foo nvidia nvidia_modeset nvidia_uvm nvidia_drm)' "$f"
    assert_success
}

@test "the edit is idempotent — a second run is a no-op with status 2" {
    load_install
    local f="$BATS_TEST_TMPDIR/mkinitcpio.conf"
    printf 'MODULES=()\n' > "$f"
    _mkinitcpio_add_nvidia_modules "$f"
    run _mkinitcpio_add_nvidia_modules "$f"
    assert_equal "$status" 2
    run grep -c 'nvidia_drm' "$f"
    assert_output "1"
}

@test "a missing MODULES line is left untouched and reported (status 1)" {
    load_install
    local f="$BATS_TEST_TMPDIR/mkinitcpio.conf"
    printf 'HOOKS=(base udev)\n' > "$f"
    run _mkinitcpio_add_nvidia_modules "$f"
    assert_equal "$status" 1
    run grep -q nvidia "$f"
    assert_failure
}

# --- the caller's errexit safety (regression) ------------------------------
# The pure functions above return non-zero on their fallback paths BY DESIGN.
# _setup_nvidia runs under `set -e` (from bin/hwe), so a bare `cn=$(_nvidia_
# codename)` or `f; rc=$?` used to abort the whole install on exactly the
# machines those fallbacks exist for. These pin that the caller absorbs it.

@test "an empty codename drives _setup_nvidia to its default arm, not an abort" {
    run bash -c '
        set -euo pipefail
        HWE_ROOT="'"$HWE_ROOT"'"
        source "$HWE_ROOT/lib/common.sh"       # warn/info/confirm/run live here
        source "$HWE_ROOT/provision/guest-install.sh"
        systemd-detect-virt() { return 1; }   # pretend bare metal
        _nvidia_gpu_present()  { return 0; }
        _distro_family()       { echo pacman; }
        pacman()               { return 0; }
        _nvidia_codename()     { return 1; }   # old hwdata: empty codename, non-zero status
        _setup_nvidia </dev/null               # confirm hits EOF, declines, returns 0 cleanly
    '
    assert_success
    [[ "$output" == *"generation is unreadable"* ]]
}

@test "a pinned HWE_NVIDIA_DRIVER selects it without probing the codename" {
    run bash -c '
        set -euo pipefail
        HWE_ROOT="'"$HWE_ROOT"'"
        export HWE_NVIDIA_DRIVER=nvidia-open-dkms
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/provision/guest-install.sh"
        systemd-detect-virt() { return 1; }
        _nvidia_gpu_present()  { return 0; }
        _distro_family()       { echo pacman; }
        pacman()               { return 0; }
        _nvidia_codename()     { echo "SHOULD-NOT-BE-CALLED"; }
        _setup_nvidia </dev/null
    '
    assert_success
    [[ "$output" == *"nvidia-open-dkms"* ]]
    [[ "$output" != *"SHOULD-NOT-BE-CALLED"* ]]
}

@test "Ubuntu VM networking moves from networkd to NetworkManager" {
    local netplan="$BATS_TEST_TMPDIR/50-hwe.yaml"
    printf 'network:\n  version: 2\n' > "$netplan"
    run bash -c '
        set -euo pipefail
        HWE_ROOT="'"$HWE_ROOT"'"
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/provision/guest-install.sh"
        run() { printf "%s\n" "$*"; }
        _setup_ubuntu_vm_network "$1"
    ' _ "$netplan"
    assert_success
    assert_output --partial 'sudo netplan set network.ethernets.all.renderer=NetworkManager'
    assert_output --partial 'sudo systemctl disable --now systemd-networkd.service'
    assert_output --partial 'sudo systemctl enable --now NetworkManager.service'
    assert_output --partial 'sudo nmcli networking on'
    assert_output --partial 'sudo netplan apply'
}
