#!/bin/bash
# Submit the archive created by build-signed.sh using the Xcode account.
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:?Supply a release version}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-z0-9.]+)?$ ]] || exit 2
revision=$(git rev-parse --verify "${2:-HEAD}^{commit}")
bash scripts/check-download-source.sh "$revision"
out="$PWD/.build/Notarization/$version"
archives=("$out"/export.*/FITPreview.xcarchive)
[[ ${#archives[@]} == 1 && -d "${archives[0]}" ]] || { echo 'Expected a single Release archive.' >&2; exit 1; }
archive="${archives[0]}"
stage=$(dirname "$archive")
app="$archive/Products/Applications/FIT Preview.app"
src="$PWD/.build/DistributionSources/$revision"
test ! -e "$out/SourceRevision.txt"
# Confirm this archive came from the requested source snapshot.
grep -Fq "$src/" "$out/compile.log"
grep -Fq '** ARCHIVE SUCCEEDED **' "$out/compile.log"
grep -Fq 'Exporting with managed Developer ID profiles' "$out/compile.log"
cmp "$src/Sources/App/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"
codesign --verify --deep --strict --all-architectures "$app"
python3 "$src/scripts/check-mapbox-bundle.py" "$app" --release
options="$out/DirectUpload.plist"
cp "$stage/Export.plist" "$options"
plutil -insert destination -string upload "$options"
plutil -insert uploadSymbols -bool NO "$options"
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$options" \
  -exportPath "$out/upload" -allowProvisioningUpdates
printf '%s\n' "$revision" > "$out/SourceRevision.txt"
