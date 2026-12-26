#!/bin/bash
# Build the tag, never package a working tree or local migration reports.
set -euo pipefail
cd "$(dirname "$0")/.."
tag=${1:-v$(./aiuser version | cut -d' ' -f2)}
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 2
git rev-parse --verify "refs/tags/$tag^{commit}" >/dev/null
name=aiuser-${tag#v}
mkdir -p dist
git -c tar.umask=0022 archive --format=tar --prefix="$name/" "refs/tags/$tag" -- \
    ai aiuser aiuser.conf aiuser-desktop.conf.in migration.py install.sh uninstall.sh \
    foot.ini weston.ini wallpaper.png README.md README.ru.md docs CHANGELOG.md SECURITY.md |
    gzip -n > "dist/$name.tar.gz"
(cd dist && sha256sum "$name.tar.gz" > "$name.tar.gz.sha256")
