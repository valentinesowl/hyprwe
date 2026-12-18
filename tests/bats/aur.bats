#!/usr/bin/env bats
# provision/guest-install.sh — the AUR helper that comes with hyprwe.

bats_require_minimum_version 1.5.0

setup() {
    load 'helper'
    hwe_setup
    # A PATH with nothing but the basics: the machine running the suite may have yay.
    export BASE="$BATS_TEST_TMPDIR/bin" MARKS="$BATS_TEST_TMPDIR/marks"
    mkdir -p "$BASE" "$MARKS"
    local t
    for t in bash mktemp rm mkdir cat sed awk grep cut head sort touch; do ln -s "$(command -v "$t")" "$BASE/$t"; done
    printf '#!/usr/bin/env bash\necho "git $*"; mkdir -p "${@: -1}"\n' > "$BASE/git"
    printf '#!/usr/bin/env bash\necho "makepkg $* in ${PWD##*/}"; exit "${MAKEPKG_RC:-0}"\n' > "$BASE/makepkg"
    ln -s "$(command -v env)" "$BASE/env"
    chmod +x "$BASE/git" "$BASE/makepkg"
}

aur_fn() {
    run bash -c '
        set -euo pipefail
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/lib/update.sh"
        PATH="$BASE"
        _pacman_retry() { echo "pacman $*"; }
        _distro_supported() { return 0; }
        _pm_missing() { :; }
        _aur_wanted() { [[ -z "${WANTED:-}" ]] || printf "%s\n" "$WANTED"; }
        "$@"
        echo reached-the-end
    ' _ "$@"
}

have() { printf '#!/usr/bin/env bash\necho "%s $*"\n' "$1" > "$BASE/$1"; chmod +x "$BASE/$1"; }

@test "a fresh Arch gets yay, even with no AUR package listed" {
    HWE_DISTRO=arch aur_fn _bootstrap_aur_helper
    assert_success
    assert_output --partial "https://aur.archlinux.org/yay-bin.git"
    assert_output --partial "makepkg -si --noconfirm in yay-bin"
    assert_output --partial "yay installed"
}

@test "a helper that is already there is kept" {
    local h
    for h in yay paru; do
        rm -f "$BASE/yay" "$BASE/paru"; have "$h"
        HWE_DISTRO=arch aur_fn _bootstrap_aur_helper
        assert_success
        assert_output "reached-the-end"
    done
}

@test "an unreachable AUR does not end the install" {
    MAKEPKG_RC=1 HWE_DISTRO=arch aur_fn _bootstrap_aur_helper
    assert_success
    assert_output --partial "could not install yay"
    refute_output --partial "yay installed"
    assert_output --partial "reached-the-end"
}

@test "no AUR helper outside Arch" {
    HWE_DISTRO=debian aur_fn _bootstrap_aur_helper
    assert_success
    assert_output "reached-the-end"
}

@test "AUR packages go through the helper that is there" {
    have paru
    WANTED=foo-bin HWE_DISTRO=arch aur_fn _aur_install
    assert_success
    assert_output --partial "paru -S --needed --noconfirm foo-bin"
}

@test "update brings yay to a machine without a helper" {
    HWE_ASSUME_YES=1 HWE_DISTRO=arch aur_fn _update_packages
    assert_success
    assert_output --partial "no AUR helper"
    assert_output --partial "yay installed"
}
