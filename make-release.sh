#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"

identity=${SUPERSNIPPETTO_SIGN_IDENTITY:-}
notary_profile=${SUPERSNIPPETTO_NOTARY_PROFILE:-}
if [[ "$identity" != 'Developer ID Application: '* || -z "$notary_profile" ]]; then
  print -u2 'Imposta SUPERSNIPPETTO_SIGN_IDENTITY con il nome completo del certificato Developer ID Application e SUPERSNIPPETTO_NOTARY_PROFILE con il profilo di notarizzazione nel Portachiavi.'
  exit 1
fi
if [[ "$(security find-identity -v -p codesigning)" != *\""$identity"\"* ]]; then
  print -u2 'Identità Developer ID Application non disponibile. Controlla che certificato e chiave privata siano nel Portachiavi.'
  exit 1
fi

./build.sh
app=SuperSnippetto.app
framework="$app/Contents/Frameworks/Sparkle.framework"
sparkle="$framework/Versions/Current"
# Sign from the helpers outwards so the app and its loaded framework share a Team ID.
sign=(codesign --force --sign "$identity" --options runtime --timestamp)
"${sign[@]}" "$sparkle/XPCServices/Installer.xpc"
"${sign[@]}" --preserve-metadata=entitlements "$sparkle/XPCServices/Downloader.xpc"
"${sign[@]}" "$sparkle/Autoupdate" "$sparkle/Updater.app"
"${sign[@]}" "$framework"
"${sign[@]}" "$app"
codesign --verify --deep --strict "$app"
codesign --verify --strict -R='identifier "it.local.SuperSnippetto" and anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app"

task_version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
task_release_dir="$PWD/.build/releases/$task_version"
task_archive="$task_release_dir/SuperSnippetto-$task_version-macOS-arm64.zip"
mkdir -p "$task_release_dir" Updates
submission_dir=$(mktemp -d)
trap 'rm -rf "$submission_dir"' EXIT
ditto -c -k --keepParent --norsrc --noextattr "$app" "$submission_dir/SuperSnippetto.zip"
xcrun notarytool submit "$submission_dir/SuperSnippetto.zip" --keychain-profile "$notary_profile" --wait --output-format json > "$task_release_dir/notary-result.json"
if [[ "$(plutil -extract status raw "$task_release_dir/notary-result.json")" != Accepted ]]; then
  print -u2 "Notarizzazione non accettata. Risultato: $task_release_dir/notary-result.json"
  exit 1
fi
xcrun stapler staple "$app"
xcrun stapler validate "$app"
codesign --verify --deep --strict "$app"

rm -f "$task_archive"
ditto -c -k --keepParent --norsrc --noextattr "$app" "$task_archive"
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
