#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for script in aiuser install.sh uninstall.sh scripts/*.sh tests/*.sh; do
    bash -n "$script"
done
[[ -L ai && $(readlink ai) == aiuser && -x aiuser && $(./ai version) == "$(./aiuser version)" ]]
./ai help | cmp - <(./aiuser help)
./ai completion bash | cmp - <(./aiuser completion bash)
bash tests/check.sh
bash tests/lifecycle.sh
