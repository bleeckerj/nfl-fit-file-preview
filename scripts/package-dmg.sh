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
if [[ ! -d "$source_root" ]]; then
  mkdir -p "$PWD/.build/DistributionSources"
  source_staging=$(mktemp -d "$PWD/.build/dist-source.XXXXXX")
  git archive "$source_commit" | tar -x -C "$source_staging"
  mv "$source_staging" "$source_root"
fi
mkdir -p "$release_dir"
if [[ -e "$release_dir/$artifact" ]]; then
  printf 'Release artifact already exists: %s\n' "$release_dir/$artifact" >&2
  exit 1
fi
printf '[%s] Building universal Release app\n' "$(date '+%H:%M:%S')"
signing_config="$source_root/Configuration/Distribution.xcconfig"
identity=$(sed -n 's/^CODE_SIGN_IDENTITY = //p' "$signing_config")
team=$(sed -n 's/^DEVELOPMENT_TEAM = //p' "$signing_config")
if [[ -z "$identity" || -z "$team" ]]; then
  printf 'Distribution signing identity or team is missing.\n' >&2
  exit 1
fi
bash "$source_root/scripts/build-signed.sh" Release "$PWD/.build/DistributionDerivedData" "$PWD/.build/SourcePackages"
source_app="$PWD/.build/DistributionDerivedData/current/FIT Preview.app"
extension="$source_app/Contents/PlugIns/FITQuickLook.appex"
thumbnails="$source_app/Contents/PlugIns/FITThumbnails.appex"
helper="$extension/Contents/XPCServices/FITMapResources.xpc"
codesign --verify --deep --strict "$source_app"
for bundle in "$source_app" "$extension" "$thumbnails" "$helper"; do
  codesign --verify --strict "$bundle"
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
staging=$(mktemp -d "$PWD/.build/dmg-stage.XXXXXX")
trap 'rm -rf "$staging"' EXIT
ditto "$source_app" "$staging/FIT Preview.app"
ln -s /Applications "$staging/Applications"
cp "$source_root/docs/INSTALL-DOWNLOAD.txt" "$staging/Installation.txt"
printf '%s\n' "$source_commit" > "$staging/SourceRevision.txt"
printf '[%s] Creating %s\n' "$(date '+%H:%M:%S')" "$artifact"
hdiutil create -volname 'FIT Preview' -srcfolder "$staging" -format UDZO "$release_dir/$artifact"
codesign --sign "$identity" --timestamp "$release_dir/$artifact"
codesign --verify --strict "$release_dir/$artifact"
hdiutil verify "$release_dir/$artifact"
cp "$source_root/docs/INSTALL-DOWNLOAD.txt" "$release_dir/Installation.txt"
cp "$staging/SourceRevision.txt" "$release_dir/SourceRevision.txt"
(cd "$release_dir" && shasum -a 256 "$artifact" > SHA256SUMS.txt)
printf '[%s] Verified package: %s/%s\n' "$(date '+%H:%M:%S')" "$release_dir" "$artifact"
