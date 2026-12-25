#!/bin/bash
# Exercise installed dispatch and rollback with the filesystem rooted in a fixture.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
unset DISPLAY WAYLAND_DISPLAY XDG_RUNTIME_DIR
export HOME=$fixture/host
src=$HOME/source
mkdir -p "$src" "$fixture/agent/workspace" "$fixture/etc/tmpfiles.d" "$fixture/run"
cp ai ai.conf *.sh migration.py *.ini wallpaper.png ai-desktop.conf.in "$src/"
cd "$src"
chmod go-w ./*
sed -i "s|/etc|$fixture/etc|g; s|/run/|$fixture/run/|g; s|/run |$fixture/run |g; s|/run)|$fixture/run)|g" ai ai.conf install.sh uninstall.sh
cat > "$fixture/mocks" <<'MOCK'
account_home() { if [[ $1 == aiuser ]]; then echo "$HOME/../agent" | xargs realpath; else echo "$HOME"; fi; }
id() {
    if [[ $1 == aiuser ]]; then echo "uid=32123 gid=32123"
    elif [[ ${2:-} == aiuser ]]; then
        case "$1" in -u|-g) echo 32123 ;; -gn|-nG) echo aiuser ;; esac
    else command id "$@"; fi
}
stat() {
    case "${!#}" in
        "$HOME"/../*) command stat "$@" ;;
        */etc*|*/run)
            case "$2" in
                %u) echo 0 ;;
                %a) echo 755 ;;
                %u:%a) if [[ -d ${!#} ]]; then echo 0:755; else echo 0:644; fi ;;
                *) command stat "$@" ;;
            esac ;;
        *) command stat "$@" ;;
    esac
}
systemctl() { return 1; }
has_dep() { type -P "$1" >/dev/null; }
agent_check() {
    case "$*" in
        *'echo reachable'*) echo blocked ;;
        *'echo accessible'*) echo accessible ;;
        *'echo yes'*) echo yes ;;
    esac
}
sudo_policy() { echo denied; }
socket_dir_ok() { return 0; }
private_dir() { return 0; }
sudo() {
    if [[ $1 == -n ]]; then shift; fi
    case "$1" in
        -v|systemd-tmpfiles) return 0 ;;
        install) shift; [[ $1 != -d ]] || shift; shift 4
            if [[ ${!#} == */ai-launcher ]]; then command install -d "$@"; else command install "$@"; fi ;;
        cp|test|rm) "$@" ;;
        --) shift; "$@" ;;
        *) return 1 ;;
    esac
}
install() {
    if [[ ${BREAK_UPDATE:-} == yes && ${!#} == */migration.py ]]; then return 42; fi
    command install "$@"
}
MOCK
sed -i "/^# Sourcing from/i source $fixture/mocks" ai
./ai doctor --preinstall > "$fixture/preflight.log" || { cat "$fixture/preflight.log"; exit 1; }
./ai install
bin=$HOME/.local/bin/ai
config=$HOME/.config/ai/ai.conf
echo '# custom' >> "$config"
echo '# new build' >> ai
if BREAK_UPDATE=yes "$bin" update --from "$src"; then exit 1; fi
if grep -q 'new build' "$bin"; then exit 1; fi
"$bin" update --from "$src"
grep -q 'new build' "$bin"
grep -q 'custom' "$config"
"$bin" uninstall --dry-run
[[ -f $config ]]
"$bin" uninstall <<< yes
[[ ! -e $config && ! -e $bin && ! -e $fixture/etc/tmpfiles.d/ai-desktop.conf ]]
echo 'Lifecycle checks passed'
