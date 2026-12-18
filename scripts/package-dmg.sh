#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:?Supply the current release version}"
source_ref="${2:-HEAD}"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-z0-9.]+)?$ ]]; then
  printf 'Use a semantic release version, for example 1.1.0-preview.4.\n' >&2
  exit 2
fi
release_dir="$PWD/releases/$version"
artifact="FIT-Preview-$version-universal.dmg"
source_commit=$(git rev-parse --verify "$source_ref^{commit}")
bash scripts/check-download-source.sh "$source_commit"
if [[ -e "$release_dir/SHA256SUMS.txt" || -e "$release_dir/SourceRevision.txt" ]]; then
  printf 'Release metadata already exists in %s. Use a new release version.\n' "$release_dir" >&2
  exit 1
fi
source_root="$PWD/.build/DistributionSources/$source_commit"
test -d "$source_root" || { echo 'Missing distribution source snapshot.' >&2; exit 1; }
mkdir -p "$release_dir"
if [[ -e "$release_dir/$artifact" ]]; then
  printf 'Release artifact already exists: %s\n' "$release_dir/$artifact" >&2
  exit 1
fi
dmgbuild="${3:-dmgbuild}"
command -v "$dmgbuild" >/dev/null || { echo 'Install dmgbuild 2.0.0 or pass its path as argument 3.' >&2; exit 1; }
signing_config="$source_root/Configuration/Distribution.xcconfig"
identity=$(sed -n 's/^CODE_SIGN_IDENTITY = //p' "$signing_config")
team=$(sed -n 's/^DEVELOPMENT_TEAM = //p' "$signing_config")
if [[ -z "$identity" || -z "$team" ]]; then
  printf 'Distribution signing identity or team is missing.\n' >&2
  exit 1
fi
notary_root="$PWD/.build/Notarization/$version"
source_app="$notary_root/notarized/FIT Preview.app"
if [[ ! -d "$source_app" || "$(cat "$notary_root/SourceRevision.txt")" != "$source_commit" ]]; then
  echo "Export the notarized app for $source_commit before packaging." >&2
  exit 1
fi
xcrun stapler validate "$source_app"
spctl --assess --type execute --verbose=4 "$source_app"
cmp "$source_root/Sources/App/AppIcon.icns" "$source_app/Contents/Resources/AppIcon.icns"
python3 scripts/check-mapbox-bundle.py "$source_app" --release
extension="$source_app/Contents/PlugIns/FITQuickLook.appex"
thumbnails="$source_app/Contents/PlugIns/FITThumbnails.appex"
helper="$extension/Contents/XPCServices/FITMapResources.xpc"
codesign --verify --deep --strict --all-architectures "$source_app"
for component in "$source_app" "$extension"; do
  test -f "$component/Contents/embedded.provisionprofile"
  entitlements=$(codesign -d --entitlements - "$component" 2>/dev/null)
  grep -Fq "$team.com.nearfuturelaboratory.fitpreview.mapbox" <<< "$entitlements"
  grep -Fq "$team.com.nearfuturelaboratory.fitpreview.shared" <<< "$entitlements"
done
build=$(sed -n "s/.*CURRENT_PROJECT_VERSION: '\(.*\)'/\1/p" "$source_root/project.yml")
for bundle in "$source_app" "$extension" "$thumbnails" "$helper"; do
  test "$(plutil -extract CFBundleVersion raw "$bundle/Contents/Info.plist")" = "$build"
  codesign --verify --strict --all-architectures "$bundle"
  signing_details=$(codesign -d --verbose=4 "$bundle" 2>&1)
  if ! grep -Fqx "Authority=$identity" <<< "$signing_details" ||
     ! grep -Fqx "TeamIdentifier=$team" <<< "$signing_details" ||
     ! grep -Eq '^CodeDirectory .*flags=.*\(runtime\)' <<< "$signing_details" ||
     ! grep -q '^Timestamp=' <<< "$signing_details"; then
    printf 'Developer ID, team, hardened runtime, or timestamp verification failed: %s\n' "$bundle" >&2
    exit 1
  fi
  printf 'Verified Developer ID, team, runtime, and timestamp: %s\n' "$bundle"
done
for binary in "$source_app/Contents/MacOS/FIT Preview" "$extension/Contents/MacOS/FITQuickLook" "$thumbnails/Contents/MacOS/FITThumbnails" "$helper/Contents/MacOS/FITMapResources"; do
  architectures=$(xcrun lipo -archs "$binary")
  if [[ " $architectures " != *' arm64 '* || " $architectures " != *' x86_64 '* ]]; then
    printf 'Missing universal architecture: %s (%s)\n' "$binary" "$architectures" >&2
    exit 1
  fi
  printf 'Verified architectures: %s\n' "$architectures"
done
printf '[%s] Creating %s\n' "$(date '+%H:%M:%S')" "$artifact"
"$dmgbuild" -s scripts/dmg-settings.py -D "app=$source_app" 'FIT Preview' "$release_dir/$artifact"
codesign --sign "$identity" --timestamp "$release_dir/$artifact"
codesign --verify --strict "$release_dir/$artifact"
hdiutil verify "$release_dir/$artifact"
cp "$source_root/docs/INSTALL-DOWNLOAD.txt" "$release_dir/Installation.txt"
printf '%s\n' "$source_commit" > "$release_dir/SourceRevision.txt"
printf 'Signed %s. Submit and staple the disk image before generating SHA256SUMS.txt.\n' "$artifact"
