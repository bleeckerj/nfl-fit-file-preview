#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
config="${1:-Debug}"
case "$config" in Debug|Release) ;; *) echo "Expected Debug or Release" >&2; exit 2 ;; esac
root="${2:-$PWD/.build/Signed/$config}"
packages="${3:-$PWD/.build/SourcePackages}"
team=$(sed -n 's/^DEVELOPMENT_TEAM = //p' Configuration/Distribution.xcconfig)
[[ "$team" = 9DCTLJ9BY7 ]] || { echo "Check the team and shared Keychain group." >&2; exit 1; }
mkdir -p "$root"
stage=$(mktemp -d "$root/export.XXXXXX")
scheme=FITPreview
project=FITPreview.xcodeproj
app_name="FIT Preview.app"
plugin=FITQuickLook.appex
if [[ "${4:-}" = --verify-quicklook ]]; then
  scheme=FITMapCheck
  project="$PWD/.build/QuickLookVerification/FITMapCheck.xcodeproj"
  app_name=FITMapCheck.app
  plugin=FITMapCheckPreview.appex
fi
archive="$stage/$scheme.xcarchive"
app="$archive/Products/Applications/$app_name"
preview="$app/Contents/PlugIns/$plugin"
printf '[%s] Archiving %s for Developer ID signing\n' "$(date '+%H:%M:%S')" "$config"
xcodebuild archive -project "$project" -scheme "$scheme" -configuration "$config" \
  -destination 'generic/platform=macOS' -derivedDataPath "$root/DerivedData" \
  -xcconfig Configuration/Distribution.xcconfig -clonedSourcePackagesDirPath "$packages" \
  -archivePath "$archive" CODE_SIGNING_ALLOWED=NO ENABLE_DEBUG_DYLIB=NO

# Preserve the sandbox requests in the intermediate archive. Xcode authorizes the
# restricted groups and embeds both profiles during automatic Developer ID export.
function prepare_component() {
  local component="$1" kind="$2" request="$stage/$2.entitlements"
  cp "Configuration/$kind.entitlements" "$request"
  if [[ "$kind" = Extension || ( "$kind" = App && "$scheme" = FITPreview ) ]]; then
    plutil -insert keychain-access-groups -json "[\"$team.com.nearfuturelaboratory.fitpreview.mapbox\"]" "$request"
    /usr/libexec/PlistBuddy -c "Add :com.apple.security.application-groups array" \
      -c "Add :com.apple.security.application-groups:0 string $team.com.nearfuturelaboratory.fitpreview.shared" "$request"
  fi
  codesign --force --sign - --options runtime --entitlements "$request" "$component"
}
prepare_component "$preview/Contents/XPCServices/FITMapResources.xpc" MapResources
if [[ "$scheme" = FITPreview ]]; then
  prepare_component "$app/Contents/PlugIns/FITThumbnails.appex" Thumbnails
fi
prepare_component "$preview" Extension
prepare_component "$app" App
printf '[%s] Exporting with managed Developer ID profiles\n' "$(date '+%H:%M:%S')"
plutil -create xml1 "$stage/Export.plist"
plutil -insert method -string developer-id "$stage/Export.plist"
plutil -insert teamID -string "$team" "$stage/Export.plist"
plutil -insert signingStyle -string automatic "$stage/Export.plist"
xcodebuild -exportArchive -archivePath "$archive" -exportPath "$stage/product" \
  -exportOptionsPlist "$stage/Export.plist" -allowProvisioningUpdates
product="$stage/product/$app_name"
codesign --verify --deep --strict "$product"
for component in "$product" "$product/Contents/PlugIns/$plugin"; do
  if [[ "$scheme" = FITMapCheck && "$component" = "$product" ]]; then continue; fi
  test -f "$component/Contents/embedded.provisionprofile"
  entitlements=$(codesign -d --entitlements - "$component" 2>/dev/null)
  grep -Fq "$team.com.nearfuturelaboratory.fitpreview.mapbox" <<< "$entitlements"
  grep -Fq "$team.com.nearfuturelaboratory.fitpreview.shared" <<< "$entitlements"
done
if [[ "$config" == Release ]]; then
  python3 scripts/check-mapbox-bundle.py "$product" --release
else
  python3 scripts/check-mapbox-bundle.py "$product"
fi
ln -sfn "$stage/product" "$root/current"
printf '[%s] Signed app at %s\n' "$(date '+%H:%M:%S')" "$product"
