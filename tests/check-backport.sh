#!/usr/bin/env bash
# Check the repository without installing packages or compiling Aurorae.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
bash -n build-aurorae-6.6.6.sh
tmp="$(mktemp)"
trap 'rm -f -- "$tmp"' EXIT
awk '/^Description: v2: Visualize checked state$/{p=1} /^PATCH$/{p=0} p' build-aurorae-6.6.6.sh > "$tmp"
cmp -- "$tmp" patches/kde-516227-visualize-checked-state.patch
dpkg --compare-versions '6.6.6-0ubuntu0.1+local1' gt '6.6.6-0ubuntu0.1'
dpkg --compare-versions '6.6.6-0ubuntu0.1+local1' lt '6.6.6-0ubuntu0.2'
dpkg --compare-versions '6.6.6-0ubuntu0.1+local1' lt '6.6.7-0ubuntu1'
echo 'PASS: Bash syntax, patch identity, Debian version ordering'
