#!/usr/bin/env bats

setup() {
    load helper
    hwe_setup
    export HOME="$BATS_TEST_TMPDIR/home" XDG_CONFIG_HOME="$BATS_TEST_TMPDIR/home/.config"
    export XDG_DATA_HOME="$HOME/.local/share" XDG_CACHE_HOME="$HOME/.cache"
    export XDG_STATE_HOME="$HOME/.local/state"
    mkdir -p "$XDG_CONFIG_HOME"
    unset HWE_VM_NAME HWE_VM_DISTRO HWE_USER_CONFIG HWE_STATE_FILE HWE_ASSUME_YES
}

audit_run() {
    run bash -euo pipefail -c '
        source "$HWE_ROOT/lib/common.sh"
        sudo() { echo "unexpected sudo $*" >&2; exit 99; }
        virsh() { echo "unexpected virsh $*" >&2; exit 98; }
        notify() { :; }
        '"$1"
}

@test "failed unmount, stale bind mounts and unreadable mount tables preserve work" {
    for fail in unmount bind table; do
        export fail
        audit_run '
            source "$HWE_ROOT/lib/cloud-cleanup.sh"
            WORK_DIR="$HOME/work"; ROOTFS="$WORK_DIR/rootfs"; LOOP=""
            mkdir -p "$ROOTFS"
            mountpoint() { [[ $fail == unmount ]]; }
            sudo() { return 1; }
            cat() { [[ $fail != table ]] || return 1; echo "1 1 1 / $ROOTFS/dev rw"; }
            cloud_cleanup 0
        '
        assert_equal "$status" 1
        [ -d "$HOME/work/rootfs" ]
    done
}

@test "unmounted build can be removed without sudo" {
    audit_run '
        source "$HWE_ROOT/lib/cloud-cleanup.sh"
        WORK_DIR="$HOME/work"; ROOTFS="$WORK_DIR/rootfs"; LOOP=""
        mkdir -p "$ROOTFS"
        cloud_cleanup 0
    '
    assert_success
    [ ! -e "$HOME/work" ]
}

@test "the graphical confirmation names and exports the resolved Ubuntu domain" {
    audit_run '
        source "$HWE_ROOT/lib/center.sh"
        virsh() {
            case "$3 $4" in
                "dominfo hwe-dev-ubuntu") return 0 ;;
                "domuuid hwe-dev-ubuntu") echo 11111111-1111-1111-1111-111111111111 ;;
                *) return 1 ;;
            esac
        }
        _center_confirm() { echo "$1"; }
        _center_terminal() { env | grep -E "^HWE_(VM_NAME|EXPECTED_VM)="; }
        _center_vm_change destroy
    '
    assert_success
    assert_output --partial "Destroy VM 'hwe-dev-ubuntu'?"
    assert_output --partial "HWE_VM_NAME=hwe-dev-ubuntu"
    assert_output --partial "HWE_EXPECTED_VM=11111111-1111-1111-1111-111111111111"
}

@test "a replacement domain never inherits confirmation" {
    audit_run '
        source "$HWE_ROOT/lib/vm.sh"
        _virsh() { echo 22222222-2222-2222-2222-222222222222; }
        vm_destroy_quiet() { echo DELETED; }
        HWE_EXPECTED_VM=old HWE_ASSUME_YES=1 vm_destroy
    '
    assert_failure
    refute_output --partial DELETED
}

@test "bad rebuild flag or missing seed never destroys the old guest" {
    for flag in --typo main; do
        export flag
        audit_run '
            source "$HWE_ROOT/lib/vm.sh"
            _vm_uuid() { echo uuid; }
            _vm_ensure_ready() { :; }
            _vm_download_base() { :; }
            _vm_collect_ssh_keys() { :; }
            _vm_build_bundle() { echo data > "$2"; }
            xorriso() { return 1; }
            vm_destroy_quiet() { echo DELETED; }
            HWE_ASSUME_YES=1 vm_rebuild "$flag"
        '
        assert_failure
        refute_output --partial DELETED
        refute_output --partial "unexpected sudo"
    done
}

@test "destroy preserves disks after failed stop or undefine" {
    for fail in destroy undefine; do
        export fail
        audit_run '
            source "$HWE_ROOT/lib/vm.sh"
            _vm_uuid() { echo uuid; }
            _virsh() {
                case "$1" in
                    domblklist) echo "file disk vda $HWE_POOL_DIR/hwe-dev.qcow2"
                                echo "file cdrom sda $HWE_POOL_DIR/hwe-dev-seed.iso" ;;
                    domstate) if [[ $fail == destroy ]]; then echo running; else echo "shut off"; fi ;;
                    "$fail") echo FAILED; return 1 ;;
                esac
            }
            HWE_ASSUME_YES=1 vm_destroy
        '
        assert_failure
        assert_output --partial FAILED
        refute_output --partial "unexpected sudo"
        refute_output --partial "removed"
    done
}

@test "image cache binds the URL and checks the actual bytes" {
    audit_run '
        source "$HWE_ROOT/lib/vm.sh"
        mkdir -p "$HWE_CACHE"
        echo image > "$HWE_BASE_IMG"
        digest="$(sha256sum < "$HWE_BASE_IMG")"
        printf "image_url=%s\ndistro=arch\nkey=%s\nimage_sha256=%s\n" \
            "$HWE_IMAGE_URL" "$HWE_VM_KEY_FP" "${digest%% *}" > "$HWE_BASE_IMG.manifest"
        _vm_cached_image
        if HWE_IMAGE_URL="https://example.invalid/${HWE_BASE_IMG##*/}" _vm_cached_image; then exit 2; fi
        echo more >> "$HWE_BASE_IMG"
        if _vm_cached_image; then exit 3; fi
        : > "$HWE_BASE_IMG"
        if _vm_cached_image; then exit 4; fi
    '
    assert_success
}

@test "deploy twice restores relative and dangling symlinks and the actual KDE file" {
    audit_run '
        source "$HWE_ROOT/provision/guest-install.sh"
        source "$HWE_ROOT/lib/theme.sh"
        HWE_ROOT="$HOME/repo"
        mkdir -p "$HWE_ROOT/config/"{kitty,hypr,color-schemes} "$XDG_DATA_HOME/color-schemes" "$HOME/dots"
        ln -s ../dots "$HOME/.config/kitty"
        ln -s ../absent "$HOME/.config/hypr"
        scheme="$XDG_DATA_HOME/color-schemes/HWE.colors"
        echo mine > "$scheme"
        touch "$HWE_ROOT/config/color-schemes/HWE.colors"
        _theme_deploy_links
        _deploy_configs
        echo unrelated > "$scheme.hwe-bak.45"
        _config_links _hwe_unlink
        [[ "$(readlink "$HOME/.config/kitty")" == ../dots ]]
        [[ "$(readlink "$HOME/.config/hypr")" == ../absent ]]
        [[ "$(cat "$scheme")" == mine && -f "$scheme.hwe-bak.45" ]]
    '
    assert_success
}

@test "uninstall preserves a manually replaced link and a preserved login shell" {
    audit_run '
        source "$HWE_ROOT/provision/guest-install.sh"
        dst="$HOME/.config/kitty"
        _hwe_link /one "$dst"
        ln -sfn /other "$dst"
        _hwe_unlink /one "$dst"
        [[ "$(readlink "$dst")" == /other ]]
        HWE_NO_ZSH=1 _setup_shell
        mkdir -p "$HOME/.local/state/hwe"
        printf "/bin/bash\n/usr/bin/zsh\n" > "$HOME/.local/state/hwe/login-shell"
        getent() { echo "u:x:0:0::/home/u:/usr/bin/zsh"; }
        HWE_ASSUME_YES=1 _restore_login_shell
    '
    assert_success
}

@test "failed publication restores the previous link and keeps the theme marker" {
    audit_run '
        source "$HWE_ROOT/lib/theme.sh"
        HWE_ROOT="$HOME/repo"
        mkdir -p "$HWE_ROOT/config/"{kitty,hypr} "$HOME/.config/kitty" "${HWE_THEME_CURRENT%/*}"
        echo mine > "$HOME/.config/kitty/file"
        echo old > "$HWE_THEME_CURRENT"
        python3() { :; }
        mv() {
            if [[ "$3" == */link && "$4" == */kitty ]]; then return 1; fi
            command mv "$@"
        }
        if theme_apply mocha; then exit 2; fi
        [[ "$(cat "$HWE_THEME_CURRENT")" == old ]]
        [[ "$(cat "$HOME/.config/kitty/file")" == mine ]]
    '
    assert_success
    refute_output --partial "applied"
}

@test "an Arch install retry keeps the original database" {
    audit_run '
        source "$HWE_ROOT/provision/guest-install.sh"
        _distro_family() { echo pacman; }
        sleep() { :; }
        sudo() { echo "$*" >> "$HOME/trace"; [[ -e "$HOME/retry" ]] || { touch "$HOME/retry"; return 1; }; }
        _pm_install kitty
        [[ $(wc -l < "$HOME/trace") == 2 ]]
        ! grep -F -- "-Sy" "$HOME/trace"
    '
    assert_success
}

@test "unattended alone never grants passwordless autologin" {
    audit_run '
        source "$HWE_ROOT/provision/guest-install.sh"
        HWE_UNATTENDED=1
        systemd-detect-virt() { return 1; }
        if HWE_VM_AUTOLOGIN=1 _vm_autologin_enabled; then exit 2; fi
        systemd-detect-virt() { [[ $1 == --vm ]]; }
        if HWE_VM_AUTOLOGIN=0 _vm_autologin_enabled; then exit 3; fi
        HWE_VM_AUTOLOGIN=1 _vm_autologin_enabled
        grep -q "HWE_VM_AUTOLOGIN=1" provision/cloud-init/user-data.tmpl
    '
    assert_success
}

@test "NVIDIA modules ignore comments, preserve partial arrays and refuse complex input" {
    audit_run '
        source "$HWE_ROOT/provision/guest-install.sh"
        f="$HOME/modules"
        printf "# nvidia_drm\nMODULES=(ext4 nvidia) # (comment)\n" > "$f"
        _mkinitcpio_add_nvidia_modules "$f"
        grep -Fxq "MODULES=(ext4 nvidia nvidia_modeset nvidia_uvm nvidia_drm) # (comment)" "$f"
        printf "MODULES=(\next4\n)\n" > "$f"
        cp "$f" "$f.orig"
        if _mkinitcpio_add_nvidia_modules "$f"; then exit 2; fi
        cmp "$f" "$f.orig"
    '
    assert_success
}

@test "a clean IPC result cannot mask a failed standalone verifier" {
    audit_run '
        source "$HWE_ROOT/lib/checkconfig.sh"
        _hypr_session_env() { :; }
        hyprctl() { echo "no errors"; }
        Hyprland() { :; }
        _hypr_verify_config() { echo "syntax error"; return 1; }
        if checkconfig_main; then exit 2; fi
        _hypr_verify_config() { return 1; }
        if checkconfig_main; then exit 3; fi
    '
    assert_success
    assert_output --partial "syntax error"
    refute_output --partial "config OK"
}

@test "rebuild prepares disk and seed before retiring the confirmed UUID" {
    audit_run '
        source "$HWE_ROOT/lib/vm.sh"
        HWE_POOL_DIR="$HOME/pool"
        _vm_uuid() { echo uuid; }
        _vm_ensure_ready() { :; }
        _vm_download_base() { :; }
        _vm_render_seed() { echo seed > "$2/seed.iso"; }
        _pool_prepare() { :; }
        _pool_put() { [[ -s "$1" ]]; }
        qemu-img() { if [[ $1 == convert ]]; then echo disk > "$5"; fi; }
        vm_destroy_quiet() {
            [[ "$1" == uuid && -s "$HWE_VM_WORK/seed.iso" && -s "$HWE_VM_WORK/disk.qcow2" ]] || return 1
            echo RETIRED
        }
        _vm_absent() { :; }
        _vm_acceleration() { echo "qemu qemu64"; }
        _vm_osinfo_name() { echo archlinux; }
        virt-install() { echo CREATED; }
        HWE_ASSUME_YES=1 vm_rebuild main
    '
    assert_success
    [[ "$output" == *RETIRED*CREATED* ]]
}

@test "uninstall only removes an unchanged generated bash start block" {
    audit_run '
        source "$HWE_ROOT/provision/guest-install.sh"
        _hwe_state_set autologin enabled
        _hwe_state_set autologin_profile created
        _autologin_unit() { echo test; }
        echo before > "$HOME/.bash_profile"
        _autologin_profile >> "$HOME/.bash_profile"
        _remove_autologin
        [[ "$(cat "$HOME/.bash_profile")" == before ]]
        _hwe_state_set autologin enabled
        _hwe_state_set autologin_profile created
        _autologin_profile >> "$HOME/.bash_profile"
        echo after >> "$HOME/.bash_profile"
        _remove_autologin
        grep -q after "$HOME/.bash_profile"
    '
    assert_success
}
