#!/usr/bin/env bash
# lib/update.sh — `hwe update`: reconcile this machine with the repo.
#
# The counterpart to `hwe doctor host`: doctor DETECTS drift, update FIXES it.
#   1. fetch, check compatibility and fast-forward only (abort on dirty or divergent trees —
#                            you drive real merges/rebases, update never guesses)
#      — if the pull moved HEAD, re-exec the pulled bin/hwe once, so the steps
#        below always run the code of the commit they are laying down
#   2. re-link configs      (_deploy_configs — idempotent, repairs the symlinks;
#                            first, what the shell replaced is retired)
#   3. re-link the CLI      (_link_cli — so `doctor`'s advertised fix is real)
#   4. re-apply the theme    (regenerate every component + live-reload)
#   5. install missing pkgs  (core + dev + your own list, AUR best-effort;
#                             confirm before it acts)
#   6. fetch newly-pinned fonts (idempotent: skips what a package already provides)
#   7. start the desktop shell if the session has none (coming from before the
#      shell, Quickshell only arrived in step 5)
#   8. enable the login screen where an earlier install left none (once; sudo)
#
# The run is told on the desktop shell's line while it goes: a stretch of light
# fills step by step ("UPDATE 60%"), and the end is said there too ("updated ·
# 3 commits"). The terminal stays the full record; the line is for the glance.
#
# Your personal layer (~/.config/hwe) is safe here — which is exactly why step 1
# can afford to be strict about a dirty tree: your settings are not in the tree.
# Step 2 recreates missing layer files, and refreshes the ones still byte-equal
# to a shipped default (userlayer.sums knows every version ever shipped). A file
# you edited is never rewritten — unless you pass --reset-defaults, which backs
# it up as .hwe-bak first.
#
# `hwe update --check` runs the read-only drift report (== hwe doctor host) and
# changes nothing. You run this yourself, so the live reload in step 3 is your
# own action — see the drive-live-envs discipline.
#
# Sourced by bin/hwe. Reuses install primitives from guest-install.sh.
# shellcheck source=provision/guest-install.sh
HWE_INSTALL_STANDALONE=1 source "$HWE_ROOT/provision/guest-install.sh"
# shellcheck source=lib/shell.sh
source "$HWE_ROOT/lib/shell.sh"

update_main() {
    [[ $# -le 1 ]] || { err "update accepts at most one flag"; return 1; }
    local check=0
    case "${1:-}" in
        --check|-n) check=1 ;;
        # Exported, not local: the flag must survive the re-exec below — the
        # pulled CLI inherits the environment, not this shell's locals.
        --reset-defaults) export HWE_RESET_DEFAULTS=1 ;;
        help|-h|--help)
            cat >&2 <<EOF
${C_BOLD}hwe update${C_RESET} — pull the repo and reconcile this machine

${C_BOLD}Usage:${C_RESET} hwe update [--check|--reset-defaults]

  (no args)   ff-only pull, re-link configs + CLI, re-apply theme, install missing pkgs + fonts
  ${C_CYAN}--check${C_RESET}     read-only drift report only (same as ${C_BOLD}hwe doctor host${C_RESET})
  ${C_CYAN}--reset-defaults${C_RESET}
              also reset edited ~/.config/hwe files to the shipped defaults
              (your versions are kept beside them as .hwe-bak backups)
EOF
            return 0 ;;
        "") ;;
        *)  err "unknown update flag: $1"; update_main help; return 1 ;;
    esac

    if [[ $check -eq 1 ]]; then
        # shellcheck source=lib/doctor.sh
        source "$HWE_ROOT/lib/doctor.sh"
        doctor_host
        return
    fi

    need git git || return 1
    _update_refuse_root || return 1

    local head_before head_after
    head_before="$(git -C "$HWE_ROOT" rev-parse HEAD 2>/dev/null || true)"
    # Where this run started — kept across the re-exec, for the closing summary.
    # A CLI too old to pass it on has already pulled: its pull left ORIG_HEAD.
    if [[ -z "${HWE_UPDATE_FROM:-}" ]]; then
        HWE_UPDATE_FROM="$head_before"
        [[ -n "${HWE_UPDATE_REEXECED:-}" ]] \
            && HWE_UPDATE_FROM="$(git -C "$HWE_ROOT" rev-parse -q --verify ORIG_HEAD 2>/dev/null || echo "$head_before")"
        export HWE_UPDATE_FROM
    fi
    _update_progress 5
    # Any way this run ends early (a refused pull, a failed step under set -e) is
    # said on the line too. An exec (the re-exec below) runs no trap: the pulled
    # CLI sets its own.
    trap '_update_progress_done "update stopped · see the terminal"' EXIT
    if [[ -z "${HWE_UPDATE_REEXECED:-}" ]]; then
        _update_pull || return 1
    fi
    head_after="$(git -C "$HWE_ROOT" rev-parse HEAD 2>/dev/null || true)"
    _update_progress 20

    # Everything sourced above — the deploy contract in guest-install.sh,
    # common.sh, this very file — is still the PRE-pull code: bash keeps the
    # definitions it loaded, not the files the pull just rewrote. Reconciling
    # with them would lay down yesterday's contract over today's tree, and void
    # the user-layer guarantee the comment below promises in exactly the release
    # that adds a skeleton file. So when the pull moved HEAD, hand the rest of
    # the run to the freshly pulled CLI and let the new commit reconcile itself.
    # Never fetch another unchecked revision after the restart.
    if [[ "$head_after" != "$head_before" && -z "${HWE_UPDATE_REEXECED:-}" ]]; then
        log "Repo advanced — restarting with the updated code"
        HWE_UPDATE_REEXECED=1 exec "$HWE_ROOT/bin/hwe" update
    fi

    # Also check an unchanged checkout, and updates started by older releases.
    _hypr_require_installed || return 1
    _user_layer_lua_preflight || return 1

    log "Reconciling this machine with the repo"
    _deploy_user_layer
    # Before the deploy: its glob would link a retired dir again while the old
    # generated files still keep it alive.
    _retire_replaced_configs
    _deploy_configs
    _link_cli
    _update_progress 35
    _update_apply_theme
    _update_progress 60
    _update_packages
    _update_progress 85
    _install_fetched_fonts
    # The theme step starts the shell — but on a machine coming from before it,
    # Quickshell was only installed a step ago, and Waybar and Mako still run.
    shell_ensure
    _update_login_screen || warn "the login screen is not set up — see above"
    _update_progress 95
    _warn_no_shell

    trap - EXIT
    _update_progress_done "$(_update_summary)"
    echo
    ok "hwe update complete."
}

# The line on the desktop shell. Best-effort and silent: from ssh, a TTY or with
# the shell down, the terminal alone tells the story.
_update_progress() {
    _shell_ipc fog progress update "$1" >/dev/null 2>&1 || true
}
_update_progress_done() {
    _shell_ipc fog progressdone "$1" >/dev/null 2>&1 || true
}

# What the closing line says: how far the checkout moved in this run.
_update_summary() {
    local n=0
    [[ -n "${HWE_UPDATE_FROM:-}" ]] \
        && n="$(git -C "$HWE_ROOT" rev-list --count "$HWE_UPDATE_FROM..HEAD" 2>/dev/null || echo 0)"
    case "$n" in
        0) echo "hwe is up to date" ;;
        1) echo "updated · 1 commit" ;;
        *) echo "updated · $n commits" ;;
    esac
}

# Root would own every file the update writes into the user's checkout and
# ~/.config. A function rather than an inline check so the suite — which runs
# as root in the CI containers — can stub it and still exercise update_main.
_update_refuse_root() {
    [[ $EUID -eq 0 ]] && die "run 'hwe update' as a normal user (it uses sudo where needed)"
    return 0
}

# Fast-forward only. Refuse to touch a repo with uncommitted TRACKED changes
# (gitignored generated files don't count) or one that can't fast-forward — those
# are yours to resolve, and a silent merge/stash here would be exactly the kind of
# surprise state change to avoid.
_update_pull() {
    git -C "$HWE_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
        || { err "$HWE_ROOT is not a git checkout — nothing to pull"; return 1; }

    if ! git -C "$HWE_ROOT" diff --quiet || ! git -C "$HWE_ROOT" diff --cached --quiet; then
        err "uncommitted changes in $HWE_ROOT — commit or stash them first"
        info "update only fast-forwards; it won't touch your work in progress"
        return 1
    fi

    local branch upstream
    branch="$(git -C "$HWE_ROOT" symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
    [[ -n "$branch" ]] || { err "HEAD is detached — check out a branch first"; return 1; }
    upstream="$(git -C "$HWE_ROOT" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null || true)"
    if [[ -z "$upstream" ]]; then
        # A clone sets tracking on its own, so this is mostly a checkout that was
        # created locally and pushed without -u. Name the fix when the matching
        # remote branch is actually there; guessing one that isn't would send the
        # user to a command that fails.
        err "branch '$branch' has no upstream to pull from"
        local remote
        remote="$(git -C "$HWE_ROOT" remote | head -n1)"
        if [[ -n "$remote" ]] && \
           git -C "$HWE_ROOT" show-ref --verify --quiet "refs/remotes/$remote/$branch"; then
            info "set it once: ${C_BOLD}git -C $HWE_ROOT branch --set-upstream-to=$remote/$branch $branch${C_RESET}"
        elif [[ -n "$remote" ]]; then
            info "'$remote' has no branch '$branch' — push it first, or switch to a tracked branch"
        else
            info "this checkout has no remote at all — add one, or update it by hand"
        fi
        return 1
    fi

    local target before
    before="$(git -C "$HWE_ROOT" rev-parse HEAD)" || return 1
    log "Fetching $upstream for $branch"
    run git -C "$HWE_ROOT" fetch || return 1
    target="$(git -C "$HWE_ROOT" rev-parse --verify '@{upstream}^{commit}')" || return 1
    git -C "$HWE_ROOT" merge-base --is-ancestor "$target" "$before" && return 0
    if ! git -C "$HWE_ROOT" merge-base --is-ancestor "$before" "$target"; then
        err "cannot fast-forward — $branch has diverged from $upstream"
        info "reconcile it yourself (git rebase / git merge), then re-run hwe update"
        return 1
    fi
    _update_candidate "$target" || return 1
    if [[ "$(git -C "$HWE_ROOT" rev-parse HEAD)" != "$before" ||
          "$(git -C "$HWE_ROOT" symbolic-ref --short HEAD)" != "$branch" ]] ||
        ! git -C "$HWE_ROOT" diff --quiet HEAD --; then
        err "checkout changed during preflight — re-run hwe update"
        return 1
    fi
    run git -C "$HWE_ROOT" merge --ff-only "$target"
}

# The config links point straight into this tree. Check the incoming version
# before moving even a single live file.
_update_candidate() (
    local stage
    stage="$(mktemp -d)" || return 1
    trap 'rm -rf -- "$stage"' EXIT
    git -C "$HWE_ROOT" archive "$1" | tar -xf - -C "$stage" || return 1
    HWE_ROOT="$stage" HWE_USER_CONFIG="$HWE_USER_CONFIG" \
        HWE_USER_SKEL="$stage/provision/userlayer" HWE_USER_SUMS="$stage/provision/userlayer.sums" \
        bash -euo pipefail -c '
            source "$HWE_ROOT/lib/common.sh"
            source "$HWE_ROOT/provision/guest-install.sh"
            _hypr_require_installed
            _user_layer_lua_preflight
        '
)

# Re-apply the currently-selected theme (regenerate every component and live
# reload). No-op-safe if nothing is selected yet.
_update_apply_theme() {
    local cur; cur="$(_theme_current)"
    [[ -n "$cur" ]] || { info "no theme selected yet — skipping theme apply"; return 0; }
    log "Re-applying theme '$cur'"
    # shellcheck source=lib/theme.sh
    source "$HWE_ROOT/lib/theme.sh"
    theme_apply "$cur"
}

# Install packages the lists name but the system lacks (core + dev + AUR). Report-only for what's already there; confirm before acting.
_update_packages() {
    _distro_supported 2>/dev/null || { info "unknown distribution — skipping package sync"; return 0; }
    local want=() missing=()
    mapfile -t want < <({ _pkgs_from core.lst; _pkgs_from dev.lst; } | _pm_translate
                        _pkgs_user packages.lst)
    if [[ ${#want[@]} -gt 0 ]]; then
        mapfile -t missing < <(_pm_missing "${want[@]}")
    fi

    if [[ ${#missing[@]} -eq 0 ]]; then
        ok "packages already in sync"
    else
        warn "${#missing[@]} package(s) from the lists are not installed:"
        info "${missing[*]}"
        if confirm "Install the missing packages now?"; then
            _pm_install "${missing[@]}"
        else
            info "skipped — install later with: ${C_BOLD}hwe update${C_RESET}"
        fi
    fi

    # AUR: the helper itself first, then whatever the AUR lists name and lack.
    if [[ "$(_distro_family)" == pacman ]] && ! _aur_helper >/dev/null; then
        warn "no AUR helper is installed"
        if confirm "Install yay now?"; then _bootstrap_aur_helper; else info "skipped"; fi
    fi
    local helper
    if helper="$(_aur_helper)"; then
        local aur=() aur_missing=()
        mapfile -t aur < <(_aur_wanted)
        if [[ ${#aur[@]} -gt 0 ]]; then
            mapfile -t aur_missing < <(_pm_missing "${aur[@]}")
            if [[ ${#aur_missing[@]} -gt 0 ]]; then
                warn "${#aur_missing[@]} AUR package(s) missing: ${aur_missing[*]}"
                if confirm "Install missing AUR packages with $helper?"; then
                    run "$helper" -S --needed --noconfirm "${aur_missing[@]}"
                fi
            fi
        fi
    fi
}
