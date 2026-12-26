#!/bin/bash
# Non-privileged tests. All account and service changes are simulated.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$PWD
for script in aiuser install.sh uninstall.sh; do bash -n "$script"; done
./aiuser completion bash | bash -n
[[ $(./aiuser version) == 'aiuser 0.5.0' ]]
source "$ROOT/aiuser"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
reject() {
    if ( "$@" ) >/dev/null 2>&1; then echo "Unexpected success: $*" >&2; exit 1; fi
}
HOST_UID=$(id -u)
HOME_HOST=$tmp
host_home_ok
chmod 750 "$tmp"
host_home_ok
reject private_dir "$tmp" "$HOST_UID"
sudo() { [[ "$1" == -v ]]; }
agent_check() { return 1; }
reject verify_shared_home
agent_check() { return 0; }
verify_shared_home
chmod 755 "$tmp"
reject host_home_ok
chmod 700 "$tmp"
AGENT=aiuser
id() {
    case "$1" in
        -nG) return 1 ;;
        -u) echo 32123 ;;
        -g) echo 32124 ;;
    esac
}
reject privileged_groups
account_home() { echo /home/testagent; }
# Test the distributed settings without relying on the checkout umask.
install -m 0600 "$ROOT/aiuser.conf" "$tmp/default.conf"
load_config "$tmp/default.conf"
[[ $NO_NEW_PRIVS == yes && $RESOURCE_LIMITS == no ]]
( MEMORY_HIGH=1024M MEMORY_MAX=1G; validate_limits )
( MEMORY_HIGH=1024K MEMORY_MAX=1M; validate_limits )
( MEMORY_HIGH=1025M MEMORY_MAX=1G; reject validate_limits )
head -n 13 aiuser.conf > "$tmp/v3"
load_config "$tmp/v3"
[[ $NO_NEW_PRIVS == yes ]]
for invalid in CONFIG_VERSION=5 NO_NEW_PRIVS=maybe CPU_QUOTA=-1 MEMORY_MAX=1G TASKS_MAX=0 RESOURCE_LIMITS=1 'MEMORY_HIGH=$(id)' AGENT_USER=root; do
    cp "$tmp/v3" "$tmp/bad"
    echo "$invalid" >> "$tmp/bad"
    reject load_config "$tmp/bad"
done
UNIT=aiuser-test.service CONFIG=/tmp/test.ini SOCKET=/run/aiuser-test/socket
systemctl() { echo no; }
reject verify_weston
systemctl() {
    if [[ "$4" == Transient ]]; then echo yes
    else echo "path=/usr/bin/env ; /usr/bin/weston --config=$CONFIG --socket=$SOCKET --width=1"; fi
}
verify_weston
COMP_WORDS=(aiuser run --no-nnp codex -C dir resume --l)
COMP_CWORD=7
_aiuser_completion
[[ ${COMPREPLY[*]} == --last ]]
# Exercise actual option parsing and argv construction without launching sudo.
init_host() { HOME_HOST=$tmp; }
mkdir -p "$tmp/.config/aiuser"
install -m 0600 aiuser.conf "$tmp/.config/aiuser/aiuser.conf"
check_isolation() { :; }
check_application() { :; }
require_deps() { :; }
limits_available() { :; }
sudo() { printf '%s\n' "$@"; }
main run codex 'a b' > "$tmp/out"
grep -qx -- '--no-new-privs' "$tmp/out"
grep -qx -- '--no-daemon' "$tmp/out"
grep -qx 'a b' "$tmp/out"
main run --no-nnp --cpu=200% --memory=4G --tasks=50 bash > "$tmp/out"
grep -qx -- '--property=MemoryMax=4G' "$tmp/out"
grep -qx -- '--property=CPUQuota=200%' "$tmp/out"
grep -qx -- '--property=TasksMax=50' "$tmp/out"
grep -qx -- '--reuid=32123' "$tmp/out"
! grep -qx -- '--no-new-privs' "$tmp/out" || exit 1
reject main run --tasks=0 bash
reject main run --cpu=100 bash
cd "$ROOT"
python3 -B tests/migration_test.py
echo 'Launcher checks passed'
