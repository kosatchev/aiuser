#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for script in aiuser install.sh uninstall.sh scripts/*.sh tests/*.sh; do
    bash -n "$script"
done
[[ -L ai && ai -ef aiuser && $(./ai version) == "$(./aiuser version)" ]]
bash tests/check.sh
bash tests/lifecycle.sh
