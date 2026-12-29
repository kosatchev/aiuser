#!/bin/bash
# Smoke-test the actual release tarball, including the installer fixture.
set -euo pipefail
cd "$(dirname "$0")/.."
tag=${1:?expected vX.Y.Z}
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
name=aiuser-${tag#v}
archive=$name.tar.gz
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
(cd dist && sha256sum -c "$archive.sha256")
[[ -s dist/release-notes.md ]]
if grep -q '^## ' dist/release-notes.md; then exit 1; fi
cp "dist/$archive" "$tmp/original"
bash scripts/package.sh "$tag"
cmp "$tmp/original" "dist/$archive"
(umask 002; tar -xzf "dist/$archive" -C "$tmp")
dir=$tmp/$name
[[ ! -e "$dir/.git" && ! -e "$dir/.venv" && ! -e "$dir/tests" && ! -e "$dir/dist" && ! -e "$dir/local" ]]
[[ -z $(find "$dir" -type f -perm /022 -print -quit) ]]
[[ $(readlink "$dir/ai") == aiuser && $("$dir/ai" version) == "aiuser ${tag#v}" ]]
mkdir "$dir/tests"
cp tests/lifecycle.sh "$dir/tests/"
if [[ $tag == v0.5.0 && -f "$dir/README.ru.md" ]]; then
    bash "$dir/tests/lifecycle.sh" --legacy
else
    for file in LICENSE README.md README_RU.md SECURITY.md SECURITY_RU.md docs/{guide,setup}{,_RU}.md docs/aiuser-help.png; do
        [[ -s "$dir/$file" ]]
    done
    git show "refs/tags/$tag:LICENSE" | cmp - "$dir/LICENSE"
    bash "$dir/tests/lifecycle.sh"
fi
echo "Verified $archive"
