#!/usr/bin/env bats
# lib/theme.sh — `hwe theme` list / validate / current.
#
# apply and pick are deliberately absent: they symlink into ~/.config, start the
# desktop shell and reload the compositor. Those belong in the VM, not in a test run.
# What is pinned here is everything that reads or reports — including the
# validate gate, which is the thing standing between a broken theme and a
# desktop rendered in the loud placeholder colour.

bats_require_minimum_version 1.5.0

setup() {
    load 'helper'
    hwe_setup
    # Point the module at scratch theme roots so tests never touch themes/.current
    # — and never see the themes of whoever is running them.
    export HWE_THEMES="$BATS_TEST_TMPDIR/themes"
    export HWE_THEMES_USER="$BATS_TEST_TMPDIR/user-themes"
    export HWE_USER_CONFIG="$BATS_TEST_TMPDIR/user-config"
    export HWE_TEMPLATES="$HWE_ROOT/templates"
    mkdir -p "$HWE_THEMES" "$HWE_THEMES_USER"
}

# Source theme.sh with the module's environment in place.
load_theme_lib() {
    source "$HWE_ROOT/lib/common.sh"
    source "$HWE_ROOT/lib/theme.sh"
}

# Copy a real shipped theme into a scratch root ($2: shipped [default] | user).
fixture_theme() {
    local name="$1" root="${2:-shipped}" dir
    [[ "$root" == user ]] && dir="$HWE_THEMES_USER/$name" || dir="$HWE_THEMES/$name"
    mkdir -p "$dir"
    cp "$HWE_ROOT/themes/default/theme.toml" "$dir/theme.toml"
    sed -i "s/^name = .*/name = \"$name\"/" "$dir/theme.toml"
    printf '%s\n' "$dir"
}

# --- theme_names / list ----------------------------------------------------

@test "theme_names lists directories that hold a theme.toml" {
    fixture_theme alpha
    fixture_theme beta
    run bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_names
    "
    assert_success
    assert_line "alpha"
    assert_line "beta"
}

@test "theme_names ignores a directory without a theme.toml" {
    fixture_theme alpha
    mkdir -p "$HWE_THEMES/not-a-theme"
    run bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_names
    "
    assert_success
    refute_line "not-a-theme"
}

@test "theme list marks the current theme" {
    fixture_theme alpha
    fixture_theme beta
    echo beta > "$HWE_THEMES/.current"
    run --separate-stderr bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES' NO_COLOR=1
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_list
    "
    assert_success
    [[ "$stderr" == *"beta *"* ]]
    [[ "$stderr" != *"alpha *"* ]]
}

# --- the two theme roots ---------------------------------------------------
# Themes you write live outside the repo, so `git pull` never collides with them
# and `git status` never shows them. Same anatomy, resolved through both roots.

@test "theme_names lists a theme of your own alongside the shipped ones" {
    fixture_theme shipped-one
    fixture_theme mine user
    run bash -c "
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_names
    "
    assert_success
    assert_line "shipped-one"
    assert_line "mine"
}

@test "a theme of your own shadows a shipped one of the same name" {
    fixture_theme frost
    fixture_theme frost user
    run bash -c "
        source '$HWE_ROOT/lib/common.sh'
        _theme_dir frost
    "
    assert_success
    assert_output "$HWE_THEMES_USER/frost"
}

@test "a shadowed name is listed once, not twice" {
    fixture_theme frost
    fixture_theme frost user
    run bash -c "
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_names
    "
    assert_success
    [ "$(grep -c '^frost$' <<< "$output")" -eq 1 ]
}

@test "theme list marks which themes are yours" {
    fixture_theme shipped-one
    fixture_theme mine user
    run --separate-stderr bash -c "
        export NO_COLOR=1
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_list
    "
    assert_success
    [[ "$stderr" == *"mine (yours)"* ]]
    [[ "$stderr" != *"shipped-one (yours)"* ]]
}

@test "validate resolves a theme that lives in the user root" {
    fixture_theme mine user
    run bash -c "
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main validate mine
    "
    assert_success
}

@test "_theme_dir returns nothing for a theme in neither root" {
    run bash -c "
        source '$HWE_ROOT/lib/common.sh'
        _theme_dir no-such-theme
    "
    assert_failure
    assert_output ""
}

@test "a directory without a theme.toml is not a theme in either root" {
    mkdir -p "$HWE_THEMES_USER/not-a-theme"
    run bash -c "
        source '$HWE_ROOT/lib/common.sh'
        _theme_dir not-a-theme
    "
    assert_failure
}

# --- theme names address a directory, so they must be one ------------------
# A name reaches us from a config file and (once themes are shareable) from
# strangers. It is concatenated into a path and handed to commands as an
# argument, so the shapes below are refused before either happens.

@test "a theme name cannot escape the theme roots" {
    for name in "../../etc" "foo/bar" "/etc/passwd" ".." "."; do
        run bash -c "
            source '$HWE_ROOT/lib/common.sh'
            _theme_dir '$name'
        "
        assert_failure
        assert_output ""
    done
}

@test "a theme name cannot start with a dash or a dot" {
    # A leading dash reads as an option to the commands we hand it to; a leading
    # dot addresses the roots' own state (.current).
    for name in "-rf" "--theme" ".current" ".hidden"; do
        run bash -c "
            source '$HWE_ROOT/lib/common.sh'
            _theme_dir '$name'
        "
        assert_failure
    done
}

@test "validate names a malformed theme name as invalid rather than missing" {
    run --separate-stderr bash -c "
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main validate '../../etc'
    "
    assert_failure
    [[ "$stderr" == *"invalid theme name"* ]]
}

@test "theme_names never offers a name _theme_dir would refuse" {
    # Otherwise a picker hands a listed name straight back and gets a failure —
    # under `set -e` in bin/hwe, that ends the command.
    fixture_theme good-theme
    mkdir -p "$HWE_THEMES/-rf"
    cp "$HWE_ROOT/themes/default/theme.toml" "$HWE_THEMES/-rf/theme.toml"
    run bash -c "
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        while IFS= read -r n; do _theme_dir \"\$n\" >/dev/null || { echo \"unresolvable: \$n\"; exit 1; }; done < <(theme_names)
    "
    assert_success
    refute_output --partial "unresolvable"
}

@test "an ordinary theme name is accepted" {
    for name in "frost" "my-theme" "my_theme" "theme.2" "a" "Frost9"; do
        run bash -c "source '$HWE_ROOT/lib/common.sh'; _theme_name_ok '$name'"
        assert_success
    done
}

# --- current ---------------------------------------------------------------

@test "theme current prints the current theme" {
    echo mocha > "$HWE_THEMES/.current"
    run bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main current
    "
    assert_success
    assert_output "mocha"
}

@test "theme current reports none when nothing is applied" {
    run bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main current
    "
    assert_success
    assert_output "(none)"
}

# --- validate --------------------------------------------------------------

@test "validate accepts every shipped theme" {
    # Deliberately WITHOUT the scratch HWE_THEMES from setup: this one test is
    # about the real themes/ tree, so theme.sh must fall back to its default.
    for dir in "$HWE_ROOT"/themes/*/; do
        [ -f "$dir/theme.toml" ] || continue
        run env -u HWE_THEMES bash -c "
            export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG'
            source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
            theme_main validate '$(basename "$dir")'
        "
        assert_success
    done
}

@test "validate rejects a theme missing a role" {
    mkdir -p "$HWE_THEMES/broken"
    cat > "$HWE_THEMES/broken/theme.toml" <<'EOF'
name = "broken"
[sem]
bg_dark = "#000000"
EOF
    run bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES' HWE_TEMPLATES='$HWE_TEMPLATES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main validate broken
    "
    assert_failure
}

@test "validate names an unknown theme rather than guessing" {
    run --separate-stderr bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main validate no-such-theme
    "
    assert_failure
    [[ "$stderr" == *"no-such-theme"* ]]
}

@test "validate without a name asks for one" {
    run --separate-stderr bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main validate
    "
    assert_failure
    [[ "$stderr" == *"no theme name"* ]]
}

# --- dispatch --------------------------------------------------------------

@test "theme with no action shows usage" {
    run --separate-stderr bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main
    "
    assert_success
    [[ "$stderr" == *"Usage:"* ]]
}

@test "an unknown theme action fails and says which" {
    run --separate-stderr bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main frobnicate
    "
    assert_failure
    [[ "$stderr" == *"unknown theme action: frobnicate"* ]]
}

@test "the documented action aliases dispatch" {
    # list|ls, apply|set, validate|check, sddm|greeter — pinned so an alias
    # cannot quietly disappear.
    for pair in "list|ls" "apply|set" "validate|check" "sddm|greeter"; do
        run bash -c "grep -qE '^\s+${pair}\)' '$HWE_ROOT/lib/theme.sh'"
        assert_success
    done
}

# --- the marker's move out of the checkout (1.3.2) ---------------------------

@test "a theme marker from before the move is migrated out of the checkout" {
    echo beta > "$HWE_THEMES/.current"
    run bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main current
    "
    assert_success
    assert_output "beta"
    # the read left a copy in the user layer — replacing the clone no longer
    # loses the choice
    run cat "$HWE_USER_CONFIG/themes/.current"
    assert_output "beta"
}

@test "the user-layer theme marker wins over a stale checkout one" {
    mkdir -p "$HWE_USER_CONFIG/themes"
    echo alpha > "$HWE_USER_CONFIG/themes/.current"
    echo beta  > "$HWE_THEMES/.current"
    run bash -c "
        export HWE_ROOT='$HWE_ROOT' HWE_USER_CONFIG='$HWE_USER_CONFIG' HWE_THEMES='$HWE_THEMES'
        source '$HWE_ROOT/lib/common.sh'; source '$HWE_ROOT/lib/theme.sh'
        theme_main current
    "
    assert_success
    assert_output "alpha"
}


# --- picker labels, current marker and fallbacks ----------------------------

hwe_theme_pick() {
    bash -c '
        set -euo pipefail
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/lib/theme.sh"
        need() { :; }
        pick() {
            printf "%s\n" "$*" > "$PICK_ARGS"
            cat > "$PICK_INPUT"
            [[ -n "$PICK_CHOICE" ]] || return 1
            printf "%s\n" "$PICK_CHOICE"
        }
        theme_apply() { printf "apply:%s\n" "$@"; }
        notify() { :; }
        theme_pick
    '
}

@test "theme picker marks the current theme and maps the answered row to its directory" {
    fixture_theme alpha
    fixture_theme beta
    printf png > "$HWE_THEMES/alpha/preview.png"
    mkdir -p "$HWE_USER_CONFIG/themes"
    echo beta > "$HWE_USER_CONFIG/themes/.current"
    export PICK_INPUT="$BATS_TEST_TMPDIR/input" PICK_ARGS="$BATS_TEST_TMPDIR/args"
    export PICK_CHOICE="1"
    run hwe_theme_pick
    assert_success
    assert_output "apply:beta"
    run grep -a 'theme-previews/beta.png' "$PICK_INPUT"
    assert_success
    run grep -a "^alpha"$'\x1f'".*alpha/preview.png" "$PICK_INPUT"
    assert_success
    run cat "$PICK_ARGS"
    assert_output --partial "--index --look themes"
    assert_output --partial "--current 1"
    assert_output --partial "--mesg beta · Enter apply · Esc cancel"
}

@test "theme picker keeps a custom display name separate from the apply value" {
    fixture_theme custom-dir user
    sed -i 's/^name = .*/name = "My Custom Theme"/' "$HWE_THEMES_USER/custom-dir/theme.toml"
    mkdir -p "$HWE_USER_CONFIG/themes"
    echo custom-dir > "$HWE_USER_CONFIG/themes/.current"
    export PICK_INPUT="$BATS_TEST_TMPDIR/input" PICK_ARGS="$BATS_TEST_TMPDIR/args"
    export PICK_CHOICE="0"
    run hwe_theme_pick
    assert_success
    assert_output "apply:custom-dir"
    run grep -a "^My Custom Theme" "$PICK_INPUT"
    assert_success
}

@test "theme picker keeps a text fallback when preview generation fails" {
    mkdir -p "$HWE_THEMES/broken"
    printf 'name = "broken"\n[sem]\nbg_dark = "#000000"\n' > "$HWE_THEMES/broken/theme.toml"
    mkdir -p "$HWE_USER_CONFIG/themes"
    echo broken > "$HWE_USER_CONFIG/themes/.current"
    export PICK_INPUT="$BATS_TEST_TMPDIR/input" PICK_ARGS="$BATS_TEST_TMPDIR/args"
    export PICK_CHOICE="0"
    run hwe_theme_pick
    assert_success
    assert_output "apply:broken"
    run cat "$PICK_INPUT"
    assert_output "broken · no preview"
}

@test "an answer that is not a row applies nothing" {
    fixture_theme alpha
    export PICK_INPUT="$BATS_TEST_TMPDIR/input" PICK_ARGS="$BATS_TEST_TMPDIR/args"
    export PICK_CHOICE="7"
    run --separate-stderr hwe_theme_pick
    assert_failure
    refute_output --partial "apply:"
}

@test "cancelling the theme picker applies nothing" {
    fixture_theme alpha
    export PICK_INPUT="$BATS_TEST_TMPDIR/input" PICK_ARGS="$BATS_TEST_TMPDIR/args"
    export PICK_CHOICE=""
    run hwe_theme_pick
    assert_success
    assert_output ""
}


# --- scheme-aware Kvantum ---------------------------------------------------

kvantum_with_scheme() {
    bash -c '
        set -euo pipefail
        HWE_KVANTUM_ROOT="$BATS_TEST_TMPDIR/kvantum-root"
        for bn in KvArc KvArcDark; do
            mkdir -p "$HWE_KVANTUM_ROOT/$bn"
            printf "<svg/>\n" > "$HWE_KVANTUM_ROOT/$bn/$bn.svg"
            printf "[General]\ntransparent=false\n" > "$HWE_KVANTUM_ROOT/$bn/$bn.kvconfig"
        done
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/lib/theme.sh"
        HOME="$BATS_TEST_TMPDIR/home"
        HWE_THEME_OUT="$BATS_TEST_TMPDIR/rendered"
        mkdir -p "$HWE_THEME_OUT/gtk-4.0" "$HWE_THEME_OUT/kvantum" "$HOME"
        if [[ "$SCHEME" == light ]]; then dark=0; else dark=1; fi
        printf "gtk-application-prefer-dark-theme=%s\n" "$dark" > "$HWE_THEME_OUT/gtk-4.0/settings.ini"
        printf "[GeneralColors]\nwindow.color=#111111\n" > "$HWE_THEME_OUT/kvantum/generalcolors.ini"
        kvantummanager() { :; }
        _theme_kvantum
    '
}

@test "light scheme selects KvArc" {
    SCHEME=light run --separate-stderr kvantum_with_scheme
    assert_success
    [[ "$stderr" == *"from KvArc "* ]]
    [[ "$stderr" != *"from KvArcDark"* ]]
}

@test "dark scheme selects KvArcDark" {
    SCHEME=dark run --separate-stderr kvantum_with_scheme
    assert_success
    [[ "$stderr" == *"from KvArcDark"* ]]
}

@test "an explicit Kvantum base wins over the light scheme" {
    local base="$BATS_TEST_TMPDIR/CustomArc"
    mkdir -p "$base"
    printf '<svg/>\n' > "$base/CustomArc.svg"
    printf '[General]\ntransparent=false\n' > "$base/CustomArc.kvconfig"
    HWE_KVANTUM_BASE="$base" SCHEME=light run --separate-stderr kvantum_with_scheme
    assert_success
    [[ "$stderr" == *"from CustomArc"* ]]
    [[ "$stderr" != *"from KvArc "* ]]
}

@test "expected manual SDDM sync is informational rather than a theme warning" {
    fixture_theme alpha
    run bash -c '
        set -euo pipefail
        source "$HWE_ROOT/lib/common.sh"
        source "$HWE_ROOT/lib/theme.sh"
        need() { :; }
        python3() { :; }
        _theme_deploy_links() { :; }
        _theme_kvantum() { :; }
        _wall_default() { printf "wall\n"; }
        _wall_activate() { :; }
        _sddm_refresh_if_free() { return 2; }
        _theme_reload() { :; }
        notify() { printf "notify:%s|%s|%s\n" "$1" "$2" "${3:-}"; }
        theme_apply alpha
    '
    assert_success
    assert_output --partial "notify:success|Theme 'alpha' applied"
    assert_output --partial "hwe theme sddm"
    refute_output --partial "applied with warnings"
}

@test "theme picker resolves a pair within the selected theme and never crosses rows" {
    local dir wall
    fixture_theme alpha
    dir="$(fixture_theme beta)"
    mkdir -p "$dir/wallpapers"
    wall="$dir/wallpapers/Blue #1.jpg"
    touch "$HWE_THEMES/alpha/wallpaper.png" "$dir/wallpaper.png" "$wall"
    export PICK_INPUT="$BATS_TEST_TMPDIR/input" PICK_ARGS="$BATS_TEST_TMPDIR/args"
    export PICK_CHOICE="1:1"
    run hwe_theme_pick
    assert_success
    assert_line "apply:beta"
    assert_line "apply:$wall"
    for PICK_CHOICE in '0:1' '1:2' '2:0' '1:-1' '1:/tmp/unlisted'; do
        run hwe_theme_pick
        assert_failure
        refute_output --partial 'apply:'
    done
}

@test "theme picker starts on the remembered photo without migrating markers on cancel" {
    local dir wall
    dir="$(fixture_theme alpha)"
    mkdir -p "$dir/wallpapers"
    wall="$dir/wallpapers/saved.jpg"
    touch "$dir/wallpaper.png" "$wall"
    echo alpha > "$HWE_THEMES/.current"
    echo "$wall" > "$dir/.current_wallpaper"
    export PICK_INPUT="$BATS_TEST_TMPDIR/input" PICK_ARGS="$BATS_TEST_TMPDIR/args"
    export PICK_CHOICE=""
    run hwe_theme_pick
    assert_success
    assert_output ""
    [[ ! -e "$HWE_USER_CONFIG/themes/.current" ]]
    [[ ! -e "$HWE_USER_CONFIG/themes/alpha/wallpapers/.current_wallpaper" ]]
    run cat "$PICK_ARGS"
    assert_output --partial "--scene $dir $wall $dir/wallpaper.png"
}
