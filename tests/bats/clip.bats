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
    list)   if [[ -n "${CLIP_LIST:-}" ]]; then printf '%s' "$CLIP_LIST"; else printf '1\tfoo\n2\tbar\n'; fi ;;
    decode) cat ;;
    delete) cat >> "$BATS_TEST_TMPDIR/deleted" ;;
    wipe)   touch "$BATS_TEST_TMPDIR/wiped" ;;
esac
SH
    # wl-copy records that it ran and with what — its mere presence is the failure.
    cat > "$FAKEBIN/wl-copy" <<SH
#!/usr/bin/env bash
cat > "$WLMARK"
SH
    chmod +x "$FAKEBIN"/*
    export FAKEBIN WLMARK HWE_REPO_ROOT="$HWE_ROOT"
    export XDG_CACHE_HOME="$BATS_TEST_TMPDIR/cache" SPEC_COPY="$BATS_TEST_TMPDIR/spec.json"
}

# The shell's picker, as pick.py talks to it: `ping` answers, `open <spec>` writes
# the reply into the FIFO the spec names — "1" cancelled, "0\n<row>" chosen.
_fake_shell() {
    cat > "$FAKEBIN/quickshell" <<'SH'
#!/usr/bin/env bash
case "$4" in
    open) cp "$5" "$SPEC_COPY"
          reply="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["reply"])' "$5")"
          # a sequence of pickers: answers taken in turn from PICK_REPLIES (one per file)
          if [[ -n "${PICK_REPLIES:-}" ]]; then
              n=$(( $(cat "$PICK_REPLIES/n" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$PICK_REPLIES/n"
              cp "$5" "$PICK_REPLIES/spec.$n"
              answer="$(cat "$PICK_REPLIES/$n" 2>/dev/null || echo 1)"
          else
              answer="$PICK_REPLY"
          fi
          printf '%s' "$answer" > "$reply" & ;;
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

# The rows the picker was given: text<TAB>icon, one per line.
_spec_rows() {
    python3 -c 'import json,sys; [print(r["text"], r.get("icon", ""), sep="\t") for r in json.load(open(sys.argv[1]))["items"]]' "$SPEC_COPY"
}

@test "an image in the history reaches the picker as a picture, text does not" {
    _fake_shell
    CLIP_LIST=$'7\t[[ binary data 2 MiB png 1920x1080 ]]\n8\thello\n' PICK_REPLY="1" run_clip show
    assert_success
    run _spec_rows
    assert_line --index 0 $'7\t[[ binary data 2 MiB png 1920x1080 ]]\t'"$XDG_CACHE_HOME/hwe/clip/7.png"
    assert_line --index 1 $'8\thello\t'
    [[ -s "$XDG_CACHE_HOME/hwe/clip/7.png" ]]
    [[ "$(stat -c %a "$XDG_CACHE_HOME/hwe/clip")" == 700 ]]
}

@test "pictures of entries gone from the history are removed" {
    _fake_shell
    mkdir -p "$XDG_CACHE_HOME/hwe/clip"
    echo old > "$XDG_CACHE_HOME/hwe/clip/3.png"
    CLIP_LIST=$'7\t[[ binary data 2 MiB png 1920x1080 ]]\n' PICK_REPLY="1" run_clip show
    assert_success
    [[ ! -e "$XDG_CACHE_HOME/hwe/clip/3.png" ]]
    [[ -e "$XDG_CACHE_HOME/hwe/clip/7.png" ]]
}

@test "wipe clears the picture cache with the history" {
    mkdir -p "$XDG_CACHE_HOME/hwe/clip"
    echo x > "$XDG_CACHE_HOME/hwe/clip/7.png"
    run_clip wipe
    assert_success
    [[ ! -e "$XDG_CACHE_HOME/hwe/clip" ]]
}

# answers for a sequence of pickers, in order
_replies() {
    PICK_REPLIES="$BATS_TEST_TMPDIR/replies"; mkdir -p "$PICK_REPLIES"; export PICK_REPLIES
    local i=0 r
    for r in "$@"; do i=$((i + 1)); printf '%s' "$r" > "$PICK_REPLIES/$i"; done
}

@test "the clipboard picker shows how to forget and clear" {
    _fake_shell
    PICK_REPLY="1" run_clip show
    assert_success
    run python3 -c 'import json,sys; s=json.load(open(sys.argv[1])); print(s["deletable"], s["mesg"])' "$SPEC_COPY"
    assert_output "True enter copy  ·  del forget  ·  shift+del clear all"
}

@test "Del forgets one entry and the list comes back on the next one" {
    _fake_shell
    _replies $'10\n2\tbar' "1"
    run_clip show
    assert_success
    assert_equal "$(cat "$BATS_TEST_TMPDIR/deleted")" $'2\tbar'
    [[ ! -e "$WLMARK" && ! -e "$BATS_TEST_TMPDIR/wiped" ]]
    run python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["selected"])' "$PICK_REPLIES/spec.2"
    assert_output "1"
}

@test "Shift+Del clears everything only after the confirmation" {
    _fake_shell
    _replies "11" $'0\n1'
    run_clip show
    assert_success
    [[ -e "$BATS_TEST_TMPDIR/wiped" ]]
    run python3 -c 'import json,sys; s=json.load(open(sys.argv[1])); print(s["selected"], s["warn"], [i["text"] for i in s["items"]])' "$PICK_REPLIES/spec.2"
    assert_output "0 True ['Cancel', 'Clear everything']"
}

@test "Shift+Del then Cancel keeps the history and goes back to it" {
    _fake_shell
    _replies "11" $'0\n0' "1"
    run_clip show
    assert_success
    [[ ! -e "$BATS_TEST_TMPDIR/wiped" ]]
    assert_equal "$(cat "$PICK_REPLIES/n")" 3
}
