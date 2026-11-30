#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
./fetch-sparkle.sh
task_build_dir="${TMPDIR:-/tmp}/supersnippetto-build"
mkdir -p "$task_build_dir/module-cache" "SuperSnippetto.app/Contents/MacOS" "SuperSnippetto.app/Contents/Resources" "SuperSnippetto.app/Contents/Frameworks"
xcrun swiftc -swift-version 5 -O -module-cache-path "$task_build_dir/module-cache" \
  -target arm64-apple-macosx13.0 -F .build/sparkle -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks Source/*.swift \
  -o "SuperSnippetto.app/Contents/MacOS/SuperSnippetto"
cp Info.plist "SuperSnippetto.app/Contents/Info.plist"
cp Resources/SuperSnippetto.sdef "SuperSnippetto.app/Contents/Resources/SuperSnippetto.sdef"
cp Resources/AppIcon.icns "SuperSnippetto.app/Contents/Resources/AppIcon.icns"
cp Resources/Sparkle-LICENSE.txt "SuperSnippetto.app/Contents/Resources/Sparkle-LICENSE.txt"
cp install-personal.sh Resources/install-update.sh "SuperSnippetto.app/Contents/Resources/"
ditto .build/sparkle/Sparkle.framework "SuperSnippetto.app/Contents/Frameworks/Sparkle.framework"
codesign --force --sign - --identifier it.local.SuperSnippetto "SuperSnippetto.app"
echo "Creata: $PWD/SuperSnippetto.app"
