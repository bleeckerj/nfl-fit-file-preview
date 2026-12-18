#!/bin/bash
# Check the actual contents of the mounted image without opening Finder.
set -euo pipefail
cd "$(dirname "$0")/.."
image="${1:?Supply a disk image}"
version="${2:?Supply the marketing version}"
build="${3:?Supply the bundle build number}"
codesign --verify --strict "$image"
hdiutil verify "$image" >/dev/null
if [[ "${4:-}" != --before-submission ]]; then
  xcrun stapler validate "$image"
  spctl --assess --type open --context context:primary-signature --verbose=4 "$image"
fi
mount=$(mktemp -d "$PWD/.build/verify-dmg.XXXXXX")
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$mount" "$image" >/dev/null
trap 'hdiutil detach "$mount" >/dev/null; rmdir "$mount" 2>/dev/null || true' EXIT
app="$mount/FIT Preview.app"
plist="$app/Contents/Info.plist"
test -s "$mount/.DS_Store"
test -s "$mount/.background.tiff"
if [[ -n "${5:-}" ]]; then
  "$5" scripts/check-dmg-layout.py "$mount"
fi
test "$(readlink "$mount/Applications")" = /Applications
test "$(plutil -extract CFBundleShortVersionString raw "$plist")" = "$version"
test "$(plutil -extract CFBundleVersion raw "$plist")" = "$build"
test "$(plutil -extract CFBundleIconFile raw "$plist")" = AppIcon
cmp Sources/App/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
codesign --verify --strict --deep --all-architectures "$app"
xcrun stapler validate "$app"
spctl --assess --type execute --verbose=4 "$app"
printf 'Verified FIT Preview %s build %s, app icon and Applications shortcut.\n' "$version" "$build"
