#!/bin/bash
# Build from an immutable tag, even when the working tree has local settings.
set -euo pipefail
cd "$(dirname "$0")/.."
tag=${1:-v$(./aiuser version | cut -d' ' -f2)}
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid tag: $tag" >&2; exit 2; }
commit=$(git rev-parse --verify "refs/tags/$tag^{commit}")
name=aiuser-${tag#v}
mkdir -p dist
tmp=$(mktemp -d dist/.build.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
documents=(README.md README_RU.md docs CHANGELOG.md SECURITY.md SECURITY_RU.md CONTRIBUTING.md LICENSE)
# Keep the original file set when reproducing the published 0.5.0 archive.
if [[ $tag == v0.5.0 ]] && git cat-file -e "$commit:README.ru.md" 2>/dev/null; then
    documents=(README.md README.ru.md docs CHANGELOG.md SECURITY.md CONTRIBUTING.md)
fi
git -c tar.umask=0022 archive --format=tar --prefix="$name/" "$commit" -- \
    ai aiuser aiuser.conf aiuser-desktop.conf.in migration.py install.sh uninstall.sh \
    foot.ini weston.ini wallpaper.png "${documents[@]}" |
    gzip -n > "$tmp/$name.tar.gz"
(
    cd "$tmp"
    sha256sum "$name.tar.gz" > "$name.tar.gz.sha256"
    sha256sum -c "$name.tar.gz.sha256"
    tar -xzf "$name.tar.gz"
    cd "$name"
    [[ -L ai && $(readlink ai) == aiuser && -x aiuser && -x install.sh && -x uninstall.sh ]]
    for file in aiuser.conf aiuser-desktop.conf.in migration.py foot.ini weston.ini wallpaper.png "${documents[@]}"; do
        [[ -s "$file" ]]
    done
    [[ $(./aiuser version) == "aiuser ${tag#v}" && $(./ai version) == "aiuser ${tag#v}" ]]
    ./ai completion bash | bash -n
    awk -v heading="## ${tag#v}" '
        /^## / { include = ($0 == heading); if (include) sections++; next }
        include { print; if (NF) lines++ }
        END { if (sections != 1 || !lines) exit 1 }
    ' CHANGELOG.md > ../release-notes.md || { echo "Missing or duplicate notes for $tag" >&2; exit 1; }
)
mv -- "$tmp/$name.tar.gz" "$tmp/$name.tar.gz.sha256" "$tmp/release-notes.md" dist/
