#!/bin/bash
# Exercise installed dispatch and rollback with the filesystem rooted in a fixture.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
legacy=no
if [[ ${1:-} == --legacy && -f README.ru.md ]]; then legacy=yes; fi
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
unset DISPLAY WAYLAND_DISPLAY XDG_RUNTIME_DIR
export HOME=$fixture/host
export PATH=$HOME/.local/bin:/usr/sbin:/usr/bin:/sbin:/bin
src=$HOME/source
mkdir -p "$src" "$fixture/agent/workspace" "$fixture/etc/tmpfiles.d" "$fixture/run"
cp aiuser aiuser.conf *.sh migration.py *.ini wallpaper.png aiuser-desktop.conf.in "$src/"
cd "$src"
chmod go-w ./*
sed -i "s|/etc|$fixture/etc|g; s|/run/|$fixture/run/|g; s|/run |$fixture/run |g; s|/run)|$fixture/run)|g" aiuser aiuser.conf install.sh uninstall.sh
cat > "$fixture/mocks" <<'MOCK'
account_home() { if [[ $1 == aiuser ]]; then echo "$HOME/../agent" | xargs realpath; else echo "$HOME"; fi; }
id() {
    if [[ $1 == -un && $# == 1 ]]; then echo testhost
    elif [[ $1 == aiuser ]]; then echo "uid=32123 gid=32123"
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
has_dep() { [[ $1 != "${MISSING_DEP:-}" ]] && type -P "$1" >/dev/null; }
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
        -v)
            auth_count=$(( ${auth_count:-0} + 1 ))
            if [[ $auth_count == "${REPLACE_ON:-1}" ]]; then
                case ${REPLACE_AT_AUTH:-} in
                    launcher) echo '# replacement after preview' > "$HOME/.local/bin/aiuser" ;;
                    completion) echo '# user completion' > "$HOME/.local/share/bash-completion/completions/aiuser" ;;
                esac
            fi
            [[ ${NO_AUTH:-} != yes ]] ;;
        systemd-tmpfiles) return 0 ;;
        install) shift; [[ $1 != -d ]] || shift; shift 4
            if [[ ${!#} == */aiuser-launcher ]]; then command install -d "$@"; else command install "$@"; fi ;;
        cp|test|rm) "$@" ;;
        --) shift; "$@" ;;
        *) return 1 ;;
    esac
}
install() {
    if [[ ${BREAK_UPDATE:-} == yes && ${!#} == */migration.py ]]; then return 42; fi
    if [[ ${BREAK_UPDATE:-} == record && ${!#} == */commands.sha256 ]]; then return 43; fi
    command install "$@"
}
MOCK
sed -i "/^# Sourcing from/i source $fixture/mocks" aiuser
./aiuser doctor --preinstall > "$fixture/preflight.log" || { cat "$fixture/preflight.log"; exit 1; }
./aiuser install
bin=$HOME/.local/bin/aiuser
config=$HOME/.config/aiuser/aiuser.conf
shortcut=$HOME/.local/bin/ai
completion=$HOME/.local/share/bash-completion/completions/ai
record=$HOME/.config/aiuser/commands.sha256
[[ -L $shortcut && -L $completion && $shortcut -ef $bin ]]
[[ $(ai version) == "$("$bin" version)" ]]
expect_status() {
    local expected=$1 status=0
    shift
    "$@" > "$fixture/status" 2>&1 || status=$?
    if [[ $status != "$expected" ]]; then cat "$fixture/status"; exit 1; fi
}
if [[ $legacy == no ]]; then
    for mode in package installed; do
        if [[ $mode == package ]]; then diagnostic=(./aiuser doctor --preinstall)
        else diagnostic=("$bin" doctor); fi
        expect_status 0 "${diagnostic[@]}"
        MISSING_DEP=getfacl expect_status 2 "${diagnostic[@]}"
        NO_AUTH=yes expect_status 3 "${diagnostic[@]}"
        MISSING_DEP=getfacl NO_AUTH=yes expect_status 2 "${diagnostic[@]}"
        chmod 755 "$HOME"
        MISSING_DEP=getfacl NO_AUTH=yes expect_status 1 "${diagnostic[@]}"
        chmod 700 "$HOME"
    done
fi
# Generated dynamically from the fixture launcher.
# shellcheck source=/dev/null
source "$completion"
complete -p ai | grep -q _aiuser_completion
echo '# custom' >> "$config"
cp "$config" "$fixture/config.before"
echo '# new build' >> aiuser
if BREAK_UPDATE=yes "$bin" update --from "$src"; then exit 1; fi
if grep -q 'new build' "$bin"; then exit 1; fi
if [[ $legacy == no ]]; then
    [[ $(stat -c %a "$record") == 600 ]]
    cp "$record" "$fixture/record.before"
    BREAK_UPDATE=record expect_status 43 "$bin" update --from "$src"
    cmp "$fixture/record.before" "$record"
    cmp "$fixture/config.before" "$config"
    if grep -q 'new build' "$bin"; then exit 1; fi
fi
"$bin" update --from "$src"
grep -q 'new build' "$bin"
cmp "$fixture/config.before" "$config"
if [[ $legacy == no ]] && cmp -s "$record" "$fixture/record.before"; then exit 1; fi
"$bin" uninstall --dry-run
[[ -f $config && -L $shortcut ]]
"$bin" uninstall <<< yes
[[ ! -e $config && ! -e $bin && ! -e $record && ! -e $fixture/etc/tmpfiles.d/aiuser-desktop.conf ]]
[[ ! -L $shortcut && ! -L $completion ]]
# A pre-existing executable elsewhere in PATH must not be shadowed.
mkdir "$fixture/other"
cp /bin/true "$fixture/other/ai"
PATH="$fixture/other:$PATH" ./aiuser install
[[ ! -L $shortcut && ! -L $completion ]]
# Existing files, including unrelated symlinks, survive updates and removal.
ln -s "$fixture/other/ai" "$shortcut"
echo 'personal completion' > "$completion"
"$bin" update --from "$src"
"$bin" uninstall <<< yes
[[ $shortcut -ef $fixture/other/ai ]]
grep -q 'personal completion' "$completion"
if [[ $legacy == yes ]]; then echo 'Legacy lifecycle checks passed'; exit 0; fi

# A pre-existing completion for the long name belongs to the user as well.
long_completion=${completion%/*}/aiuser
echo 'my completion' > "$long_completion"
./aiuser install
"$bin" update --from "$src"
"$bin" uninstall <<< yes
grep -Fxq 'my completion' "$long_completion"
mv "$long_completion" "$fixture/personal"

# Even a trusted, same-owner executable can replace the installed command.
# Never source it during removal or overwrite it during reinstall.
./aiuser install
printf '%s\n' '#!/bin/bash' 'touch "$HOME/unexpected"' > "$bin"
cp "$bin" "$fixture/replacement"
echo 'edited' > "$long_completion"
expect_status 1 bash "$HOME/.config/aiuser/uninstall.sh" --dry-run
[[ ! -e $HOME/unexpected ]]
expect_status 1 ./aiuser install
expect_status 1 ./aiuser update --from "$src"
./aiuser uninstall --dry-run > "$fixture/plan"
grep -Fq "KEEP    $bin " "$fixture/plan"
grep -Fq "KEEP    $long_completion " "$fixture/plan"
./aiuser uninstall <<< yes
cmp "$bin" "$fixture/replacement"
grep -Fxq edited "$long_completion"
[[ ! -e $HOME/unexpected && ! -e $config && ! -e $record ]]
expect_status 1 ./aiuser install

# Missing or malformed records never authorize overwriting arbitrary files.
mv "$bin" "$fixture/saved-command"
./aiuser install
cp "$record" "$fixture/saved-record"
echo 'invalid record' > "$record"
expect_status 1 ./aiuser uninstall --dry-run
expect_status 1 ./aiuser update --from "$src"
mv "$record" "$fixture/invalid-record"
expect_status 1 ./aiuser update --from "$src"
./aiuser uninstall --dry-run > "$fixture/plan"
grep -Fq "KEEP    $bin " "$fixture/plan"
cp "$fixture/saved-record" "$record"
"$bin" uninstall <<< yes
[[ ! -e $bin && -e $long_completion ]]

# Recheck the plan after confirmation, including a change during authentication.
mv "$long_completion" "$fixture/edited-completion"
./aiuser install
cp "$bin" "$fixture/before-auth"
# The installer authenticates first for the account check, then for system files.
REPLACE_ON=2 REPLACE_AT_AUTH=launcher expect_status 1 ./aiuser update --from "$src"
grep -Fxq '# replacement after preview' "$bin"
cp "$fixture/before-auth" "$bin"
REPLACE_ON=2 REPLACE_AT_AUTH=completion ./aiuser update --from "$src"
grep -Fxq '# user completion' "$long_completion"
REPLACE_AT_AUTH=launcher ./aiuser uninstall <<< yes > "$fixture/confirmed"
grep -Fq "KEEP    $bin " "$fixture/confirmed"
grep -Fxq '# replacement after preview' "$bin"
grep -Fxq '# user completion' "$long_completion"
[[ ! -e $config && ! -e $record ]]
echo 'Lifecycle checks passed'
