#!/bin/bash
set -euo pipefail

# Xcode registers the intermediate app, including when running unit tests.
# Only the exported app has access to the shared Mapbox Keychain group.
case "$TARGET_BUILD_DIR" in
  */Build/Products/*|*/ArchiveIntermediates/FITPreview/InstallationBuildProductsLocation/Applications) ;;
  *) exit 0 ;;
esac
app="$TARGET_BUILD_DIR/$FULL_PRODUCT_NAME"
[[ "$FULL_PRODUCT_NAME" == 'FIT Preview.app' && -d "$app" ]] || exit 0
[[ "$(plutil -extract CFBundleIdentifier raw -o - "$app/Contents/Info.plist")" == 'com.nearfuturelaboratory.fitpreview' ]] || exit 1
lsregister='/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister'
"$lsregister" -u "$app"
