#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"

./build.sh
plist_buddy=/usr/libexec/PlistBuddy
version=$("$plist_buddy" -c 'Print CFBundleShortVersionString' Info.plist)
build=$("$plist_buddy" -c 'Print CFBundleVersion' Info.plist)
release_dir="$PWD/.build/releases/$version"
archive="SuperSnippetto-$version-installer-macOS-arm64.zip"
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT
app="$work_dir/Installa SuperSnippetto.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$release_dir"

xcrun swiftc -parse-as-library -swift-version 5 -O -target arm64-apple-macosx13.0 \
  -module-cache-path "${TMPDIR:-/tmp}/supersnippetto-build/module-cache" \
  Installer/main.swift -o "$app/Contents/MacOS/InstallaSuperSnippetto"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>it.local.SuperSnippetto.PersonalInstaller</string>
  <key>CFBundleName</key><string>Installa SuperSnippetto</string>
  <key>CFBundleExecutable</key><string>InstallaSuperSnippetto</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$build</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
PLIST
plutil -lint "$app/Contents/Info.plist"
cp Resources/AppIcon.icns install-personal.sh "$app/Contents/Resources/"
ditto -c -k --keepParent --norsrc --noextattr SuperSnippetto.app "$app/Contents/Resources/SuperSnippetto.zip"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto -c -k --keepParent --norsrc --noextattr "$app" "$work_dir/$archive"
mv "$work_dir/$archive" "$release_dir/$archive"
( cd "$release_dir"; shasum -a 256 "$archive" > "$archive.sha256" )
print "Installer pronto: $release_dir/$archive"
