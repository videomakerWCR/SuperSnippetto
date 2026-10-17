#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
./build.sh
task_version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
task_release_dir="$PWD/.build/releases/$task_version"
task_archive="$task_release_dir/SuperSnippetto-$task_version-macOS-arm64.zip"
mkdir -p "$task_release_dir" Updates
codesign --verify --deep --strict SuperSnippetto.app
rm -f "$task_archive"
ditto -c -k --keepParent --norsrc --noextattr SuperSnippetto.app "$task_archive"
(
  cd "$task_release_dir"
  shasum -a 256 "${task_archive:t}" > "${task_archive:t}.sha256"
)
.build/sparkle/bin/generate_appcast --account it.local.SuperSnippetto.updates \
  --maximum-deltas 0 --link https://github.com/videomakerWCR/SuperSnippetto \
  --download-url-prefix "https://github.com/videomakerWCR/SuperSnippetto/releases/download/v$task_version/" \
  -o Updates/appcast.xml "$task_release_dir"
xcrun swift -module-cache-path "${TMPDIR:-/tmp}/supersnippetto-build/module-cache" verify-release.swift Updates/appcast.xml "$task_archive" Info.plist
echo "Release pronta: $task_archive"
