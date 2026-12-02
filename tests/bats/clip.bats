#!/usr/bin/env bats
# lib/clip.sh — `hwe clip`: the clipboard-history picker.
#
# The one behaviour worth pinning without a compositor is that cancelling the
# picker must NOT touch the clipboard. Fake cliphist/wl-copy and a stand-in for
# the desktop shell on PATH let us observe whether wl-copy was reached; the real
# scripts/pick.py runs in between.

bats_require_minimum_version 1.5.0

setup() {
    load 'helper'
    hwe_setup

    FAKEBIN="$BATS_TEST_TMPDIR/bin"; mkdir -p "$FAKEBIN"
    WLMARK="$BATS_TEST_TMPDIR/wl-copy.ran"

    cat > "$FAKEBIN/cliphist" <<'SH'
#!/usr/bin/env bash
case "$1" in
    list)   printf '1\tfoo\n2\tbar\n' ;;
    decode) cat ;;
    wipe)   : ;;
esac
SH
    # wl-copy records that it ran and with what — its mere presence is the failure.
    cat > "$FAKEBIN/wl-copy" <<SH
#!/usr/bin/env bash
cat > "$WLMARK"
SH
    chmod +x "$FAKEBIN"/*
    export FAKEBIN WLMARK HWE_REPO_ROOT="$HWE_ROOT"
}

# The shell's picker, as pick.py talks to it: `ping` answers, `open <spec>` writes
# the reply into the FIFO the spec names — "1" cancelled, "0\n<row>" chosen.
_fake_shell() {
    cat > "$FAKEBIN/quickshell" <<'SH'
#!/usr/bin/env bash
case "$4" in
    open) reply="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["reply"])' "$5")"
          printf '%s' "$PICK_REPLY" > "$reply" & ;;
esac
exit 0
SH
    chmod +x "$FAKEBIN/quickshell"
}

run_clip() {
    run --separate-stderr bash -c '
        set -euo pipefail
        export PATH="$FAKEBIN:$PATH" XDG_RUNTIME_DIR="$BATS_TEST_TMPDIR"
        HWE_ROOT="$HWE_REPO_ROOT"
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/lib/clip.sh"
        clip_main "$@"
    ' _ "$@"
}

@test "a cancelled picker leaves the clipboard untouched" {
    _fake_shell
    PICK_REPLY="1" run_clip show
    assert_success
    [[ ! -e "$WLMARK" ]]
}

@test "a real pick is copied" {
    _fake_shell
    PICK_REPLY=$'0\n1\tfoo' run_clip show
    assert_success
    [[ -e "$WLMARK" ]]
    assert_equal "$(cat "$WLMARK")" $'1\tfoo'
}

@test "clip help is not an error" {
    run_clip help
    assert_success
    [[ "$stderr" == *"usage: hwe clip"* ]]
}

@test "an unknown clip action fails and says which" {
    run_clip frobnicate
    assert_failure
    [[ "$stderr" == *"unknown clip action: frobnicate"* ]]
}
