#!/bin/bash
# Install local launcher files. Invoke as hostuser, never with sudo.
set -euo pipefail
umask 077
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
fail() { printf 'install-ai: %s\n' "$*" >&2; exit 1; }
[[ "$(id -un)" == hostuser && "$(id -u)" != 0 && "$HOME" == /home/hostuser ]] || fail 'Run as hostuser, without sudo.'
[[ "$(stat -c '%u:%a' -- "$HOME")" == "$(id -u):700" && ! -L "$HOME" ]] || fail 'Protect host home (0700) before installing.'
SRC="$(realpath -e -- "$(dirname -- "${BASH_SOURCE[0]}")")"
case "$SRC" in "$HOME"|"$HOME"/*) ;; *) fail 'Extract the archive inside your private home, NOT the shared workspace.' ;; esac
for file in ai install.sh weston.ini ai-desktop.conf; do
    [[ -f "$SRC/$file" && ! -L "$SRC/$file" && -O "$SRC/$file" ]] || fail "Unexpected source file: $SRC/$file"
    mode="$(stat -c %a -- "$SRC/$file")"
    (( (8#$mode & 022) == 0 )) || fail "Source writable by group/others: $SRC/$file"
done
[[ "$(id -gn hostuser)" == hostuser && "$(id -gn aiuser)" == aiuser ]] || fail 'Unexpected primary group; inspect ai-desktop.conf before adapting.'
[[ -d /home/aiuser/workspace && ! -L /home/aiuser/workspace ]] || fail 'Workspace missing or a symlink.'
for cmd in sudo systemd-tmpfiles systemctl systemd-run flock setfacl getfacl weston wayland-info; do
    command -v "$cmd" >/dev/null || fail "Missing dependency: $cmd"
done
cd "$HOME"
bash -n "$SRC/ai"
# No automatic revocation of existing access. Migration requires an explicit decision.
HOST_RUNTIME="/run/user/$(id -u)"
if [[ -e "$HOST_RUNTIME" || -L "$HOST_RUNTIME" ]]; then
    [[ ! -L "$HOST_RUNTIME" && "$(stat -c '%u:%a' -- "$HOST_RUNTIME")" == "$(id -u):700" ]] ||
        fail "Host runtime is not private. Inspect getfacl $HOST_RUNTIME; see README migration section."
fi
systemctl --user show-environment >/dev/null 2>&1 || fail 'Run from a normal user session with systemd.'
if systemctl --user is-active --quiet ai-weston.service; then fail 'Stop old Weston using ai stop first.'; fi
for pair in /run/ai-desktop:hostuser /run/aiuser-runtime:aiuser; do
    path="${pair%:*}"; owner="${pair##*:}"
    if [[ -e "$path" || -L "$path" ]]; then
        [[ -d "$path" && ! -L "$path" && "$(stat -c %u -- "$path")" == "$(id -u "$owner")" ]] || fail "Unexpected object: $path; inspect manually."
    fi
done
[[ ! -e /run/ai-desktop/wayland-aiuser && ! -L /run/ai-desktop/wayland-aiuser ]] || fail 'Existing nested socket. Close old Weston or inspect stale socket manually.'
mkdir -p "$HOME/.local/bin" "$HOME/.config/ai"
for dir in "$HOME/.local/bin" "$HOME/.config/ai"; do
    [[ "$(realpath -e -- "$dir")" == "$dir" && -O "$dir" ]] || fail "Unsafe destination directory: $dir"
done
for dest in "$HOME/.local/bin/ai" "$HOME/.config/ai/weston.ini"; do
    if [[ -e "$dest" || -L "$dest" ]]; then
        [[ -f "$dest" && ! -L "$dest" && -O "$dest" ]] || fail "Unsafe destination: $dest"
    fi
done
STAMP="$(date +%Y%m%d-%H%M%S)-$$"
DEST=/etc/tmpfiles.d/ai-desktop.conf
sudo -v
if sudo test -L "$DEST"; then fail "Unexpected symlink: $DEST"; fi
if sudo test -e "$DEST"; then
    sudo test -f "$DEST" || fail "Unexpected destination: $DEST"
    sudo cp -a -- "$DEST" "$DEST.backup-$STAMP"
    printf 'Backup: %s\n' "$DEST.backup-$STAMP"
fi
# Only the two dedicated /run directories are configured; no recursive changes.
sudo install -o root -g root -m 0644 -- "$SRC/ai-desktop.conf" "$DEST"
sudo systemd-tmpfiles --create "$DEST"
# tmpfiles may log and ignore a malformed ACL: verify the effective result.
EXPECTED_ACL="$(printf 'user::rwx\nuser:%s:--x\ngroup::---\nmask::--x\nother::---' "$(id -u aiuser)")"
[[ "$(getfacl -cpn -- /run/ai-desktop)" == "$EXPECTED_ACL" ]] || fail 'tmpfiles did not create the expected ACL. Inspect the system configuration.'
[[ "$(stat -c '%u:%a' -- /run/aiuser-runtime)" == "$(id -u aiuser):700" ]] || fail 'tmpfiles did not create the private agent runtime.'
backup_install() {
    local source="$1" destination="$2" mode="$3"
    if [[ -e "$destination" ]]; then
        cp -a -- "$destination" "$destination.backup-$STAMP"
        printf 'Backup: %s\n' "$destination.backup-$STAMP"
    fi
    install -m "$mode" -- "$source" "$destination"
}
backup_install "$SRC/ai" "$HOME/.local/bin/ai" 0700
backup_install "$SRC/weston.ini" "$HOME/.config/ai/weston.ini" 0600
printf '\nInstalled. Run: %s/.local/bin/ai doctor\n' "$HOME"
printf 'No changes to Codex, workspace, sudoers, user groups or host runtime ACL.\n'
