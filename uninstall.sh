#!/bin/bash
# Remove only a matching v3 launcher installation. Run as the primary user.
set -euo pipefail
umask 077
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
fail() { printf 'uninstall-ai: %s\n' "$*" >&2; exit 1; }
usage() { printf 'Usage: bash uninstall.sh [--dry-run | --help]\nRun from the trusted v3 package as the primary user, without sudo.\n'; }
case "${1:-}" in
    '') [[ $# == 0 ]] || fail 'Unexpected argument.'; DRY=no ;;
    --dry-run) [[ $# == 1 ]] || fail 'Unexpected arguments.'; DRY=yes ;;
    -h|--help) [[ $# == 1 ]] || fail 'Unexpected arguments.'; usage; exit 0 ;;
    *) usage >&2; exit 1 ;;
esac
[[ "$(id -u)" != 0 && -d "$HOME" && ! -L "$HOME" && "$(stat -c '%u:%a' -- "$HOME")" == "$(id -u):700" && "$(realpath -e -- "$HOME")" == "$HOME" ]] || fail 'Run without sudo from a private physical home (0700).'
SRC=$(realpath -e -- "$(dirname -- "${BASH_SOURCE[0]}")")
case "$SRC" in "$HOME"|"$HOME"/*) ;; *) fail 'Keep the package inside your private home, not the agent workspace.' ;; esac
for file in ai uninstall.sh; do
    [[ -f "$SRC/$file" && ! -L "$SRC/$file" && -O "$SRC/$file" ]] || fail "Unexpected source file: $SRC/$file"
    mode=$(stat -c %a -- "$SRC/$file")
    (( (8#$mode & 022) == 0 )) || fail "Source writable by group/others: $SRC/$file"
done
cd "$HOME"
# Use the same trusted parser as the installer. Never source installed ai.conf
# or execute the installed launcher, which may be incomplete or damaged.
source "$SRC/ai"
fail() { printf 'uninstall-ai: %s\n' "$*" >&2; exit 1; }
init_host
BIN="$HOME_HOST/.local/bin/ai"
CONF="$HOME_HOST/.config/ai/ai.conf"
COMPLETION="$HOME_HOST/.local/share/bash-completion/completions/ai"
LOCK="$STATE/desktop.lock"
RULE=/etc/tmpfiles.d/ai-desktop.conf
# Config is removed LAST, so an interrupted removal can be retried.
FILES=("$BIN" "$CONFIG" "$COMPLETION" "$CONF")
SYSTEM_FILES=("$RULE" "$FOOT_CONFIG" "$WALLPAPER")
exists() { [[ -e "$1" || -L "$1" ]]; }
check_user_paths() {
    local dir path mode
    for dir in "$HOME_HOST/.local" "$HOME_HOST/.local/bin" "$HOME_HOST/.local/share" \
        "$HOME_HOST/.local/share/bash-completion" "$HOME_HOST/.local/share/bash-completion/completions" \
        "$HOME_HOST/.config" "$HOME_HOST/.config/ai" "$HOME_HOST/.local/state" "$STATE"; do
        if exists "$dir"; then
            [[ -d "$dir" && ! -L "$dir" && -O "$dir" && "$(realpath -e -- "$dir")" == "$dir" ]] || fail "Unsafe directory: $dir"
            mode=$(stat -c %a -- "$dir")
            (( (8#$mode & 022) == 0 )) || fail "Directory writable by group/others: $dir"
        fi
    done
    for path in "${FILES[@]}" "$LOCK"; do
        if exists "$path"; then trusted_file "$path" || fail "Unsafe installed file: $path"; fi
    done
}
check_user_paths
if ! exists "$CONF"; then
    # No guessing defaults, even if the source checkout contains ai.conf.
    for path in "$BIN" "$CONFIG" "$COMPLETION" "${SYSTEM_FILES[@]}"; do
        if exists "$path"; then fail "Installed ai.conf missing but $path remains. Restore the matching configuration or inspect the README manual recovery steps."; fi
    done
    printf 'No managed v3 installation remains. Backups, runtime directories and the state lock (if any) are preserved.\n'
    exit 0
fi
load_config "$CONF"
expected_rules() {
    printf 'd %s 0700 %s %s -\na %s - - - - u::rwx,u:%s:--x,g::---,m::--x,o::---\nd %s 0700 %s %s -\n' \
        "$SOCKET_DIR" "$HOST_UID" "$HOST_GID" "$SOCKET_DIR" "$AGENT_UID" "$RUNTIME" "$AGENT_UID" "$AGENT_GID"
}
check_rule() {
    local dir mode actual
    for dir in /etc /etc/tmpfiles.d; do
        [[ -d "$dir" && ! -L "$dir" && "$(stat -c %u -- "$dir")" == 0 ]] || fail "Unsafe system directory: $dir"
        mode=$(stat -c %a -- "$dir")
        (( (8#$mode & 022) == 0 )) || fail "System directory writable by group/others: $dir"
    done
    if exists "$APPEARANCE_DIR"; then
        [[ -d "$APPEARANCE_DIR" && ! -L "$APPEARANCE_DIR" && "$(stat -c '%u:%a' -- "$APPEARANCE_DIR")" == 0:755 ]] || fail "Unsafe appearance directory: $APPEARANCE_DIR"
    fi
    local asset
    for asset in "$FOOT_CONFIG" "$WALLPAPER"; do
        if exists "$asset"; then
            [[ -f "$asset" && ! -L "$asset" && "$(stat -c '%u:%a' -- "$asset")" == 0:644 ]] || fail "Unsafe appearance file: $asset"
        fi
    done
    if exists "$RULE"; then
        [[ -f "$RULE" && ! -L "$RULE" && "$(stat -c %u -- "$RULE")" == 0 ]] || fail "Unsafe system rule: $RULE"
        mode=$(stat -c %a -- "$RULE")
        (( (8#$mode & 022) == 0 )) || fail "System rule writable by group/others: $RULE"
        actual=$(awk 'NF && $1 !~ /^#/ { $1=$1; print }' "$RULE") || fail "Cannot read $RULE"
        [[ "$actual" == "$(expected_rules)" ]] || fail "System rule does not match installed ai.conf: $RULE. Inspect manually; nothing will be removed automatically."
    fi
}
check_desktop() {
    local transient commandline
    DESKTOP_ACTIVE=no
    if has_dep systemctl && systemctl --user show-environment >/dev/null 2>&1; then
        local state
        state=$(systemctl --user show -p ActiveState --value "$UNIT") || fail "Cannot determine state of $UNIT."
        case "$state" in
            inactive|failed) ;;
            active)
                transient=$(systemctl --user show -p Transient --value "$UNIT") || fail "Cannot inspect $UNIT."
                commandline=$(systemctl --user show -p ExecStart --value "$UNIT") || fail "Cannot inspect $UNIT."
                [[ "$transient" == yes && "$commandline" == *'path=/usr/bin/env ;'* && \
                   "$commandline" == *" /usr/bin/weston --config=$CONFIG --socket=$SOCKET "* ]] || fail "Active unit $UNIT does not look like this launcher's transient Weston. Inspect manually."
                DESKTOP_ACTIVE=yes ;;
            *) fail "Unit $UNIT is in state $state; finish the start/stop operation first." ;;
        esac
    fi
    if [[ "$DESKTOP_ACTIVE" == no ]] && exists "$SOCKET"; then
        fail "Unmanaged or stale socket: $SOCKET. Close Weston or inspect the socket manually."
    fi
}
check_rule
check_desktop
printf 'Removal plan for %s (agent: %s):\n' "$HOST" "$AGENT"
if [[ "$DESKTOP_ACTIVE" == yes ]]; then printf '  STOP    %s (user service)\n' "$UNIT"; else printf '  SKIP    %s (no active managed desktop detected)\n' "$UNIT"; fi
for path in "${SYSTEM_FILES[@]}" "${FILES[@]}"; do
    if exists "$path"; then printf '  REMOVE  %s\n' "$path"; else printf '  SKIP    %s (absent)\n' "$path"; fi
done
printf '  KEEP    %s and %s (temporary runtime directories)\n' "$SOCKET_DIR" "$RUNTIME"
printf '  KEEP    backups, state lock, users, Codex, workspace, other files and ACLs\n'
if [[ "$DRY" == yes ]]; then printf '\nDry run: nothing was changed.\n'; exit 0; fi
printf '\nClose other ai launcher/install commands before continuing.\n'
read -r -p 'Remove this installation? [y/N] ' answer || fail 'Confirmation required; nothing removed.'
case "$answer" in y|Y|yes|YES) ;; *) printf 'Cancelled. Nothing removed.\n'; exit 0 ;; esac
# Use the existing desktop lock, if any; retain its inode so a waiting process
# cannot acquire a different lock. Do not run install/start concurrently.
check_user_paths
if exists "$LOCK"; then
    require_deps flock
    exec 9<"$LOCK"
    flock -n -x 9 || fail 'Another desktop start/stop is in progress. Retry when it finishes.'
fi
check_rule
check_desktop
# Authenticate before stopping anything; sudo is only needed for fixed system files.
for path in "${SYSTEM_FILES[@]}"; do
    if exists "$path"; then require_deps sudo; sudo -v || fail 'Cannot authenticate.'; break; fi
done
if [[ "$DESKTOP_ACTIVE" == yes ]]; then systemctl --user stop "$UNIT" || fail "Could not stop $UNIT."; fi
check_desktop
[[ "$DESKTOP_ACTIVE" == no ]] || fail "Unit $UNIT is still active."
check_rule
# Remove appearance files before the rule; keep the directory/backups.
for path in "$FOOT_CONFIG" "$WALLPAPER" "$RULE"; do
    if exists "$path"; then sudo -- /usr/bin/rm -- "$path"; fi
done
check_user_paths
for path in "${FILES[@]}"; do
    if exists "$path"; then rm -- "$path"; fi
done
printf '\nUninstalled. Backups, runtime directories, state lock and agent data were preserved.\n'
printf 'Open a new Bash or run: complete -r ai 2>/dev/null || true\n'
printf 'Reboot after closing agent applications if you want to clear old runtime objects.\n'
