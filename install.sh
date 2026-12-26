#!/bin/bash
# Install a trusted v2-derived launcher from the primary user's private home.
set -euo pipefail
umask 077
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
fail() { printf 'install-ai: %s\n' "$*" >&2; exit 1; }
[[ "$(id -u)" != 0 && -d "$HOME" && ! -L "$HOME" && "$(stat -c '%u:%a' -- "$HOME")" =~ ^$(id -u):7[05]0$ && "$(realpath -e -- "$HOME")" == "$HOME" ]] || fail 'Run without sudo from a private physical home (0700 or 0750).'
SRC=$(realpath -e -- "$(dirname -- "${BASH_SOURCE[0]}")")
case "$SRC" in "$HOME"|"$HOME"/*) ;; *) fail 'Extract the package in the private host home, NOT in the agent workspace.' ;; esac
for file in ai install.sh uninstall.sh migration.py ai.conf weston.ini foot.ini wallpaper.png ai-desktop.conf.in; do
    [[ -f "$SRC/$file" && ! -L "$SRC/$file" && -O "$SRC/$file" ]] || fail "Unexpected source: $SRC/$file"
    mode=$(stat -c %a -- "$SRC/$file")
    (( (8#$mode & 022) == 0 )) || fail "Source writable by group/others: $SRC/$file"
done
cd "$HOME"
bash -n "$SRC/ai"
# Import trusted program functions, never source the data file ai.conf.
source "$SRC/ai"
fail() { printf 'install-ai: %s\n' "$*" >&2; exit 1; }
require_deps sudo systemd-tmpfiles getfacl
init_host
check_package_path "$SRC"
settings=$SRC/ai.conf
case "$#:${1:-}" in
    0:) ;;
    1:--update) settings=$HOME_HOST/.config/ai/ai.conf ;;
    *) fail 'Usage: install.sh [--update]' ;;
esac
load_config "$settings"
check_agent_policy
[[ "$NO_NEW_PRIVS" != yes && "$RESOURCE_LIMITS" != yes ]] || require_deps setpriv
[[ "$RESOURCE_LIMITS" != yes ]] || require_deps systemd-run
bash -n "$SRC/uninstall.sh"
[[ -d "$WORKSPACE" && ! -L "$WORKSPACE" && "$(realpath -e -- "$WORKSPACE")" == "$WORKSPACE" ]] || fail "Workspace missing or not a physical directory: $WORKSPACE"
if [[ -e "$HOST_RUNTIME" || -L "$HOST_RUNTIME" ]]; then
    private_dir "$HOST_RUNTIME" "$HOST_UID" || fail "Host runtime is not private. Inspect getfacl $HOST_RUNTIME; no ACL is revoked automatically."
fi
[[ ! -L /run && "$(stat -c '%u:%a' /run)" == 0:755 ]] || fail 'Unexpected /run ownership or mode; inspect manually.'

# Existing configuration is used only to identify a previous installation.
# No user manager is required on a headless machine.
check_stopped() {
    local old_unit="$1" old_socket="$2" state
    if has_dep systemctl && systemctl --user show-environment >/dev/null 2>&1; then
        state=$(systemctl --user show -p ActiveState --value "$old_unit" 2>/dev/null) || state=unknown
        case "$state" in inactive|failed) ;; *) fail "Stop or inspect $old_unit first (state: $state)." ;; esac
    fi
    [[ ! -e "$old_socket" && ! -L "$old_socket" ]] || fail "Existing socket: $old_socket. Stop Weston or inspect stale socket manually."
}
canonical_rules() { awk 'NF && $1 !~ /^#/ { $1=$1; print }' "$1"; }
expected_rules() {
    printf 'd %s 0700 %s %s -\na %s - - - - u::rwx,u:%s:--x,g::---,m::--x,o::---\nd %s 0700 %s %s -\n' \
        "$SOCKET_DIR" "$HOST_UID" "$HOST_GID" "$SOCKET_DIR" "$AGENT_UID" "$RUNTIME" "$AGENT_UID" "$AGENT_GID"
}
old_expected=''
old_conf="$HOME_HOST/.config/ai/ai.conf"
if [[ -e "$old_conf" || -L "$old_conf" ]]; then
    # Check old unit/socket even when the new configuration changes their names.
    old_expected=$(load_config "$old_conf"; check_stopped "$UNIT" "$SOCKET"; expected_rules) || fail 'Previous installation could not be validated.'
else
    # v2 used these fixed names; no personal account name is assumed.
    check_stopped ai-weston.service /run/ai-desktop/wayland-aiuser
    if id aiuser >/dev/null 2>&1; then
        old_expected=$(printf 'd /run/ai-desktop 0700 %s %s -\na /run/ai-desktop - - - - u::rwx,u:aiuser:--x,g::---,m::--x,o::---\nd /run/aiuser-runtime 0700 aiuser %s -' "$HOST" "$(id -gn "$HOST")" "$(id -gn aiuser)")
    fi
fi
check_stopped "$UNIT" "$SOCKET"
# Do not adopt or repair unexpected existing objects in /run.
if [[ -e "$SOCKET_DIR" || -L "$SOCKET_DIR" ]]; then
    socket_dir_ok || fail "Unexpected existing socket directory/ACL: $SOCKET_DIR"
fi
if [[ -e "$RUNTIME" || -L "$RUNTIME" ]]; then
    private_dir "$RUNTIME" "$AGENT_UID" || fail "Unexpected existing agent runtime: $RUNTIME"
fi

# Validate/create one directory at a time, before writing through it.
for dir in "$HOME_HOST/.local" "$HOME_HOST/.local/bin" "$HOME_HOST/.local/share" \
    "$HOME_HOST/.local/share/bash-completion" "$HOME_HOST/.local/share/bash-completion/completions" \
    "$HOME_HOST/.config" "$HOME_HOST/.config/ai"; do
    if [[ ! -e "$dir" && ! -L "$dir" ]]; then mkdir -m 700 -- "$dir"; fi
    [[ -d "$dir" && ! -L "$dir" && -O "$dir" && "$(realpath -e -- "$dir")" == "$dir" ]] || fail "Unsafe destination directory: $dir"
    mode=$(stat -c %a -- "$dir")
    (( (8#$mode & 022) == 0 )) || fail "Destination directory writable by group/others: $dir"
done
BIN="$HOME_HOST/.local/bin/ai"
COMPLETION="$HOME_HOST/.local/share/bash-completion/completions/ai"
UNINSTALL=$HOME_HOST/.config/ai/uninstall.sh
MIGRATION=$HOME_HOST/.config/ai/migration.py
for dest in "$UNINSTALL" "$MIGRATION" "$BIN" "$old_conf" "$CONFIG" "$COMPLETION"; do
    if [[ -e "$dest" || -L "$dest" ]]; then trusted_file "$dest" || fail "Unsafe destination: $dest"; fi
done
TMP=$(mktemp -d "$HOME_HOST/.ai-install.XXXXXXXX")
# Record a destination only after its backup succeeds, before overwriting it.
changed=() backups=() privileged=()
remember() {
    local path=$1 backup= root=$2
    local -a prefix=()
    [[ "$root" != yes ]] || prefix=(sudo)
    if [[ -e "$path" ]]; then
        backup="$path.backup-$STAMP"
        [[ ! -e "$backup" && ! -L "$backup" ]] || fail "Backup exists: $backup"
        "${prefix[@]}" cp -a -- "$path" "$backup"
        printf 'Backup: %s\n' "$backup"
    fi
    changed+=("$path"); backups+=("$backup"); privileged+=("$root")
}
cleanup() {
    local rc=$? i
    local -a prefix
    trap - EXIT
    if (( rc != 0 )); then
        for ((i=${#changed[@]}-1; i>=0; i--)); do
            prefix=()
            [[ "${privileged[i]}" != yes ]] || prefix=(sudo -n)
            if [[ -n "${backups[i]}" ]]; then
                "${prefix[@]}" cp -a --remove-destination -- "${backups[i]}" "${changed[i]}" ||
                    printf 'Restore manually: %s\n' "${backups[i]}" >&2
            else
                "${prefix[@]}" rm -f -- "${changed[i]}" || printf 'Inspect: %s\n' "${changed[i]}" >&2
            fi
        done
    fi
    rm -rf -- "$TMP"
    exit "$rc"
}
trap cleanup EXIT
STAMP="$(date +%Y%m%d-%H%M%S)-$$"
DEST=/etc/tmpfiles.d/ai-desktop.conf
# Values were restricted by load_config; ensure the rendered root configuration
# has exactly the three expected directives, not arbitrary tmpfiles commands.
sed -e "s|@SOCKET_DIR@|$SOCKET_DIR|g" -e "s|@RUNTIME_DIR@|$RUNTIME|g" \
    -e "s|@HOST_UID@|$HOST_UID|g" -e "s|@HOST_GID@|$HOST_GID|g" \
    -e "s|@AGENT_UID@|$AGENT_UID|g" -e "s|@AGENT_GID@|$AGENT_GID|g" \
    "$SRC/ai-desktop.conf.in" > "$TMP/ai-desktop.conf"
new_expected=$(expected_rules)
[[ "$(canonical_rules "$TMP/ai-desktop.conf")" == "$new_expected" ]] || fail 'Unexpected rendered tmpfiles rules.'
bash "$SRC/ai" completion bash > "$TMP/completion"
bash -n "$TMP/completion"
# Fixed shared appearance files: root-owned and readable by the agent.
# Do not adopt symlinks or directories/files with unexpected ownership/modes.
[[ -d /etc && ! -L /etc && "$(stat -c '%u:%a' -- /etc)" == 0:755 ]] || fail 'Unexpected /etc ownership or mode.'
if [[ -e "$APPEARANCE_DIR" || -L "$APPEARANCE_DIR" ]]; then
    [[ -d "$APPEARANCE_DIR" && ! -L "$APPEARANCE_DIR" && "$(stat -c '%u:%a' -- "$APPEARANCE_DIR")" == 0:755 ]] || fail "Unsafe appearance directory: $APPEARANCE_DIR"
fi
for dest in "$FOOT_CONFIG" "$WALLPAPER"; do
    if [[ -e "$dest" || -L "$dest" ]]; then
        [[ -f "$dest" && ! -L "$dest" && "$(stat -c '%u:%a' -- "$dest")" == 0:644 ]] || fail "Unsafe appearance file: $dest"
        [[ -f "$DEST" ]] || fail "Existing appearance file without a previous system rule: $dest"
    fi
done
sudo -v
if sudo test -L "$DEST"; then fail "Unexpected symlink: $DEST"; fi
if sudo test -e "$DEST"; then
    sudo test -f "$DEST" || fail "Unexpected destination: $DEST"
    [[ "$(stat -c %u -- "$DEST")" == 0 ]] || fail "Non-root-owned system configuration: $DEST"
    mode=$(stat -c %a -- "$DEST")
    (( (8#$mode & 022) == 0 )) || fail "Unsafe system configuration: $DEST"
    existing=$(canonical_rules "$DEST")
    [[ "$existing" == "$new_expected" || ( -n "$old_expected" && "$existing" == "$old_expected" ) ]] || fail 'Existing system configuration does not match this or the previous installation. Inspect manually.'
fi
remember "$DEST" yes
sudo install -o root -g root -m 0644 -- "$TMP/ai-desktop.conf" "$DEST"
sudo systemd-tmpfiles --create "--prefix=$SOCKET_DIR" "--prefix=$RUNTIME" "$DEST"
socket_dir_ok || fail 'tmpfiles did not create the expected socket ACL. Inspect system configuration.'
private_dir "$RUNTIME" "$AGENT_UID" || fail 'tmpfiles did not create the private agent runtime.'
backup_install() {
    local source="$1" destination="$2" mode="$3"
    remember "$destination" no
    install -m "$mode" -- "$source" "$destination"
}
# Copy, do not render or edit the two INI files or the PNG.
if [[ ! -d "$APPEARANCE_DIR" ]]; then
    sudo install -d -o root -g root -m 0755 -- "$APPEARANCE_DIR"
fi
for asset in foot.ini wallpaper.png; do
    dest="$APPEARANCE_DIR/$asset"
    remember "$dest" yes
    sudo install -o root -g root -m 0644 -- "$SRC/$asset" "$dest"
done
backup_install "$SRC/ai" "$BIN" 0700
if [[ "$settings" != "$old_conf" ]]; then backup_install "$settings" "$old_conf" 0600; fi
backup_install "$SRC/uninstall.sh" "$UNINSTALL" 0700
backup_install "$SRC/migration.py" "$MIGRATION" 0600
backup_install "$SRC/weston.ini" "$CONFIG" 0600
backup_install "$TMP/completion" "$COMPLETION" 0600
printf '\nInstalled. Run: %s doctor\n' "$BIN"
printf 'No changes to Codex, workspace, sudoers, user groups or host runtime ACL.\n'
