#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
task_dependency_dir="$PWD/.build/sparkle"
task_archive="$task_dependency_dir/Sparkle-2.10.0.tar.xz"
mkdir -p "$task_dependency_dir"
if [[ ! -f "$task_archive" ]]; then
  curl --fail --location --silent --show-error --proto '=https' --proto-redir '=https' \
    'https://github.com/sparkle-project/Sparkle/releases/download/2.10.0/Sparkle-2.10.0.tar.xz' -o "$task_archive"
fi
[[ "$(shasum -a 256 "$task_archive" | cut -d ' ' -f 1)" == 'c2bf58aa8387266ac179357b1415d6f2635f044da8be41042af32425dae6da0c' ]]
if [[ ! -d "$task_dependency_dir/Sparkle.framework" ]]; then
  tar -xf "$task_archive" -C "$task_dependency_dir"
fi
codesign --verify --deep --strict "$task_dependency_dir/Sparkle.framework"
