#!/usr/bin/env bash
# Called only for this process's private, user-owned build directory.
_cloud_unmounted() {
    local mounts target decoded
    mounts="$(cat /proc/self/mountinfo)" || return 1
    [[ -n "$mounts" ]] || return 1
    while read -r _ _ _ _ target _; do
        [[ "$target" == /* ]] || return 1
        printf -v decoded '%b' "$target" || return 1
        [[ "$decoded" != "$WORK_DIR" && "$decoded" != "$WORK_DIR/"* ]] || return 1
    done <<< "$mounts"
}

_cloud_release() {
    if mountpoint -q "$ROOTFS"; then
        sudo umount -R "$ROOTFS" || return 1
    fi
    _cloud_unmounted || return 1
    if [[ -n "$LOOP" ]]; then
        sudo losetup -d "$LOOP" || return 1
    fi
    # The unmounted rootfs is an empty directory. Never recurse into it as root.
    if [[ -d "$ROOTFS" ]]; then rmdir "$ROOTFS" || return 1; fi
    rm -rf --one-file-system -- "$WORK_DIR"
}

cloud_cleanup() {
    local rc="$1"
    trap - EXIT
    if ! _cloud_release; then
        err "could not safely clean up build directory: $WORK_DIR (loop: ${LOOP:-none})"
        return 1
    fi
    return "$rc"
}
