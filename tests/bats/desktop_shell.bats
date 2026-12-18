#!/usr/bin/env bats
# The desktop shell (config/quickshell/hwe) seen from hwe: `hwe shell`, the move
# away from waybar/mako/rofi on an existing machine, and `hwe update`'s line.
# Nothing here starts a real Quickshell — the process seams are overridden.

bats_require_minimum_version 1.5.0

setup() {
    load 'helper'
    hwe_setup
    export HWE_REPO_ROOT="$HWE_ROOT"
    export TEST_HOME="$BATS_TEST_TMPDIR/home"
    mkdir -p "$TEST_HOME/.config"
}

# ── hwe shell ─────────────────────────────────────────────────────────────
shell_start_fn() {
    bash -c '
        set -euo pipefail
        HWE_ROOT="$HWE_REPO_ROOT"
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/lib/shell.sh"
        need() { :; }
        sleep() { :; }
        pkill() { printf "pkill:%s\n" "$*" >> "$BATS_TEST_TMPDIR/calls"; return 1; }
        _shell_qs() { printf "qs:%s\n" "$*" >> "$BATS_TEST_TMPDIR/calls"; touch "$BATS_TEST_TMPDIR/up"; }
        _shell_running() { [[ "${ALREADY:-0}" == 1 || -e "$BATS_TEST_TMPDIR/up" ]]; }
        shell_start
    '
}

@test "starting the shell first stops what it replaced, then starts one instance" {
    run --separate-stderr shell_start_fn
    assert_success
    run cat "$BATS_TEST_TMPDIR/calls"
    assert_line "pkill:-x waybar"
    assert_line "pkill:-x mako"
    assert_line "pkill:-x swayosd-server"
    assert_line "qs:-n -d"
    # mako goes before the shell: it would hold the notification name
    [[ "$output" == *"pkill:-x mako"*"qs:-n -d"* ]]
}

@test "a running shell is left alone" {
    ALREADY=1 run --separate-stderr shell_start_fn
    assert_success
    [[ ! -e "$BATS_TEST_TMPDIR/calls" ]]
}

@test "the shell is found by name unless a path is given" {
    run bash -c '
        HWE_ROOT="$HWE_REPO_ROOT"
        source "$HWE_ROOT/lib/common.sh"
        quickshell() { printf "%s|%s|%s\n" "${QS_CONFIG_NAME:-}" "${QS_CONFIG_PATH:-}" "$*"; }
        unset QS_CONFIG_PATH
        _shell_ipc fog answer
        QS_CONFIG_PATH=/dev/shell _shell_ipc fog answer
    '
    assert_success
    assert_line "hwe||ipc call fog answer"
    assert_line "|/dev/shell|ipc call fog answer"
}

@test "an unknown shell action fails and says which" {
    run --separate-stderr "$HWE_ROOT/bin/hwe" shell frobnicate
    assert_failure
    [[ "$stderr" == *"unknown shell action: frobnicate"* ]]
}

# ── retiring waybar, mako and rofi on a machine deployed before ──────────
# Runs a snippet with the installer (and with it the doctor's) functions loaded.
retire_fn() {
    bash -c '
        set -euo pipefail
        HWE_ROOT="$HWE_REPO_ROOT"
        HOME="$TEST_HOME"
        source "$HWE_ROOT/lib/common.sh"
        HWE_INSTALL_STANDALONE=1 source "$HWE_ROOT/provision/guest-install.sh"
        eval "$1"
    ' _ "$1"
}

# A clone as a 2.2 machine leaves it after the pull: the tracked files are gone,
# what `hwe theme` generated there is not — and ~/.config links into it.
old_clone() {
    local root="$BATS_TEST_TMPDIR/root"
    mkdir -p "$root/config/waybar" "$root/config/mako" "$root/config/rofi"
    touch "$root/config/waybar/"{colors.css,config.jsonc,theme.css} "$root/config/mako/config" \
          "$root/config/rofi/"{colors,center,wallpaper,powermenu,theme,keys}.rasi
    echo "$root"
}

@test "a 2.2 machine's generated leftovers go, and with them our links" {
    local root; root="$(old_clone)"
    ln -s "$root/config/waybar" "$TEST_HOME/.config/waybar"
    ln -s "$root/config/mako" "$TEST_HOME/.config/mako"
    run --separate-stderr retire_fn "HWE_ROOT='$root'; _retire_replaced_configs"
    assert_success
    [[ ! -e "$root/config/waybar" && ! -e "$root/config/mako" && ! -e "$root/config/rofi" ]]
    [[ ! -L "$TEST_HOME/.config/waybar" && ! -L "$TEST_HOME/.config/mako" ]]
}

@test "retiring keeps what is not ours: a foreign file, a foreign link, a real dir" {
    local root; root="$(old_clone)"
    echo mine > "$root/config/rofi/my.rasi"                          # someone's own file
    ln -s "$root/config/rofi" "$TEST_HOME/.config/rofi"
    ln -s "/elsewhere/mako" "$TEST_HOME/.config/mako"               # someone else's link
    rm -rf "$root/config/waybar"; mkdir "$TEST_HOME/.config/waybar" # a real directory
    run --separate-stderr retire_fn "HWE_ROOT='$root'; _retire_replaced_configs"
    assert_success
    [[ -f "$root/config/rofi/my.rasi" && ! -e "$root/config/rofi/keys.rasi" ]]
    [[ -L "$TEST_HOME/.config/rofi" && -L "$TEST_HOME/.config/mako" ]]
    [[ -d "$TEST_HOME/.config/waybar" ]]
}

@test "update retires before it deploys, and starts the shell after the packages" {
    run update_fn 'declare -f update_main'
    assert_success
    [[ "$output" == *"_retire_replaced_configs;"*"_deploy_configs;"* ]]
    [[ "$output" == *"_update_packages;"*"shell_ensure;"* ]]
    [[ "$output" == *"_update_packages;"*"_update_login_screen ||"* ]]      # SDDM is one of them
}

# ── shell_ensure ──────────────────────────────────────────────────────────
ensure_fn() {
    bash -c '
        set -euo pipefail
        HWE_ROOT="$HWE_REPO_ROOT"
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/lib/shell.sh"
        quickshell() { :; }
        _shell_running() { [[ "${ALREADY:-0}" == 1 ]]; }
        shell_start() { echo started; }
        shell_ensure
    '
}

@test "shell_ensure starts the shell in a session that has none" {
    HYPRLAND_INSTANCE_SIGNATURE=sig WAYLAND_DISPLAY=wayland-1 run ensure_fn
    assert_success
    assert_output started
}

@test "shell_ensure leaves a running shell and a TTY alone" {
    HYPRLAND_INSTANCE_SIGNATURE=sig WAYLAND_DISPLAY=wayland-1 ALREADY=1 run ensure_fn
    assert_success
    assert_output ""
    # No display to draw on (a TTY, ssh): the next login's autostart starts it.
    HYPRLAND_INSTANCE_SIGNATURE=sig WAYLAND_DISPLAY="" run ensure_fn
    assert_success
    assert_output ""
}

@test "doctor reports a link kept alive by 2.2's generated files as drift" {
    local root; root="$(old_clone)"
    ln -s "$root/config/waybar" "$TEST_HOME/.config/waybar"
    run --separate-stderr retire_fn "
        source \"\$HWE_ROOT/lib/doctor.sh\"
        HWE_ROOT='$root'
        command() { [[ \"\$2\" != quickshell && \"\$2\" != mako ]] && builtin command \"\$@\"; }
        _distro_family() { echo pacman; }
        _doctor_shell
    "
    assert_failure
    [[ "$stderr" == *"left over from before the desktop shell: ~/.config/waybar"* ]]
}

@test "doctor reports a dangling link to a replaced config as drift" {
    ln -s "$HWE_ROOT/config/rofi" "$TEST_HOME/.config/rofi"
    run --separate-stderr retire_fn '
        source "$HWE_ROOT/lib/doctor.sh"
        command() { [[ "$2" != quickshell && "$2" != mako ]] && builtin command "$@"; }
        _distro_family() { echo pacman; }
        _doctor_shell
    '
    assert_failure
    [[ "$stderr" == *"dangling symlink: ~/.config/rofi"* ]]
}

# ── hwe update on the line ────────────────────────────────────────────────
# Runs a snippet with lib/update.sh loaded.
update_fn() {
    bash -c '
        set -euo pipefail
        HWE_ROOT="$HWE_REPO_ROOT"
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/lib/update.sh"
        eval "$1"
    ' _ "$1"
}

@test "the closing line counts the commits this run brought" {
    local r="$BATS_TEST_TMPDIR/repo"
    git init -q "$r"
    git -C "$r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m one
    local from; from="$(git -C "$r" rev-parse HEAD)"
    git -C "$r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m two
    git -C "$r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m three
    run update_fn "HWE_ROOT='$r' HWE_UPDATE_FROM='$from' _update_summary"
    assert_output "updated · 2 commits"
    run update_fn "HWE_ROOT='$r' HWE_UPDATE_FROM=\$(git -C '$r' rev-parse HEAD) _update_summary"
    assert_output "hwe is up to date"
}

@test "progress is silent and harmless without the shell" {
    run update_fn '
        quickshell() { echo "no instance" >&2; return 255; }
        _update_progress 40
        _update_progress_done "updated · 1 commit"
        echo still-here
    '
    assert_success
    assert_output "still-here"
}
