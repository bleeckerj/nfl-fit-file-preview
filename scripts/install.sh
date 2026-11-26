#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source_app="$PWD/.build/DerivedData/Build/Products/Debug/FIT Preview.app"
target_app="$HOME/Applications/FIT Preview.app"
extensions=(FITQuickLook FITThumbnails)
extension_ids=(com.nearfuturelaboratory.fitpreview.quicklook com.nearfuturelaboratory.fitpreview.thumbnails)
lsregister='/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister'
configuration_resource='Contents/PlugIns/FITQuickLook.appex/Contents/Resources/MapLibreConfiguration.json'

has_mapbox_token() {
  local token
  token=$(/usr/bin/plutil -extract publicToken raw -o - "$1" 2>/dev/null) || return 1
  [[ "$token" =~ ^pk\.[A-Za-z0-9._-]+$ ]]
}

if [[ ! -d "$source_app" ]]; then
  printf 'Build first with bash scripts/build.sh\n' >&2
  exit 1
fi
if [[ -e "$target_app" ]]; then
  if [[ "${1:-}" != '--update' ]]; then
    printf 'An app already exists at %s. Use --update to back up and replace FIT Preview.\n' "$target_app" >&2
    exit 1
  fi
  current_id=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$target_app/Contents/Info.plist")
  if [[ "$current_id" != 'com.nearfuturelaboratory.fitpreview' ]]; then
    printf 'The existing app has a different bundle identifier; installation stopped.\n' >&2
    exit 1
  fi
fi
if [[ -f Configuration/MapLibre.local.json ]] || has_mapbox_token "$target_app/$configuration_resource"; then
  if ! has_mapbox_token "$source_app/$configuration_resource"; then
    printf 'This build would disable Blackbird and Satellite. Rebuild with the local Mapbox configuration before installing.\n' >&2
    exit 1
  fi
fi
codesign --verify --deep --strict "$source_app"
mkdir -p "$HOME/Applications"
staging=$(mktemp -d "$HOME/Applications/.fit-preview-install.XXXXXX")
ditto "$source_app" "$staging/FIT Preview.app"
codesign --verify --deep --strict "$staging/FIT Preview.app"
if [[ -e "$target_app" ]]; then
  mkdir -p .build/PreviousInstalls
  backup=$(mktemp -d "$PWD/.build/PreviousInstalls/install.XXXXXX")
  mv "$target_app" "$backup/FIT Preview.app"
  printf 'Previous build saved at %s/FIT Preview.app\n' "$backup"
fi
mv "$staging/FIT Preview.app" "$target_app"
rmdir "$staging"
codesign --verify --deep --strict "$target_app"
# Xcode and distribution builds can register additional copies with the same ID.
# Remove only this project's build copies; their files and backups stay available.
for index in "${!extensions[@]}"; do
  extension_id="${extension_ids[$index]}"
  suffix="/Contents/PlugIns/${extensions[$index]}.appex"
  registrations=$(/usr/bin/pluginkit -m -A -D -v -i "$extension_id")
  while IFS= read -r registration; do
    case "$registration" in
      *"$PWD/.build/"*"$suffix")
        candidate="$PWD/.build/${registration#*"$PWD/.build/"}"
        if [[ -d "$candidate" ]] && [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$candidate/Contents/Info.plist")" == "$extension_id" ]]; then
          /usr/bin/pluginkit -r "$candidate"
          "$lsregister" -u "${candidate%"$suffix"}"
          printf 'Unregistered build copy: %s\n' "$candidate"
        fi
        ;;
    esac
  done <<< "$registrations"
done
# Register the installed app last so removing an older build cannot remove its type declarations.
"$lsregister" -f "$target_app"
for index in "${!extensions[@]}"; do
  /usr/bin/pluginkit -a "$target_app/Contents/PlugIns/${extensions[$index]}.appex"
  /usr/bin/pluginkit -e use -i "${extension_ids[$index]}"
done
/usr/bin/qlmanage -r
for index in "${!extensions[@]}"; do
  extension_id="${extension_ids[$index]}"
  extension_path="$target_app/Contents/PlugIns/${extensions[$index]}.appex"
  registrations=$(/usr/bin/pluginkit -m -v -i "$extension_id")
  if [[ "$registrations" != *"$extension_path"* ]]; then
    /usr/bin/pluginkit -a "$extension_path"
    /usr/bin/pluginkit -e use -i "$extension_id"
    registrations=$(/usr/bin/pluginkit -m -v -i "$extension_id")
  fi
  if [[ "$registrations" != *"$extension_path"* ]]; then
    printf 'The installed extension could not be verified: %s\n' "${extensions[$index]}" >&2
    exit 1
  fi
  printf '%s\n' "$registrations"
done
printf '[%s] Installed %s\nSelect a FIT, GPX, TCX, or KML file in Finder and press the space bar.\n' "$(date '+%H:%M:%S')" "$target_app"
