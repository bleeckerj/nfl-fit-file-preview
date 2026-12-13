#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "${1:-}" != '--live-providers' && "${1:-}" != '--public' ]]; then
  printf 'Usage: bash scripts/verify-quicklook.sh --public|--live-providers [--reuse-build]\nThis requests fixed public test regions from the map providers.\n' >&2
  exit 2
fi
verification_dir="$PWD/.build/QuickLookVerification"
host_app="$verification_dir/DerivedData/Build/Products/Debug/FITMapCheck.app"
preview_extension="$host_app/Contents/PlugIns/FITMapCheckPreview.appex"
extension_id='com.nearfuturelaboratory.fitpreview.mapcheck.quicklook'
lsregister='/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister'
mkdir -p "$verification_dir"
cp Verification/QuickLook/ProbeController.swift "$verification_dir/ProbeController.swift"
cp Verification/QuickLook/Host.swift "$verification_dir/Host.swift"
cleanup() {
  if [[ -d "$preview_extension" ]]; then /usr/bin/pluginkit -r "$preview_extension" >/dev/null 2>&1 || true; fi
  if [[ -d "$host_app" ]]; then "$lsregister" -u "$host_app" >/dev/null 2>&1 || true; fi
  local standalone="$verification_dir/DerivedData/Build/Products/Debug/FITMapCheckPreview.appex"
  if [[ -d "$standalone" ]]; then /usr/bin/pluginkit -r "$standalone" >/dev/null 2>&1 || true; fi
}
trap cleanup EXIT
if [[ "${2:-}" != '--reuse-build' ]]; then
  printf '[%s] Building isolated Quick Look verification app\n' "$(date '+%H:%M:%S')"
  xcodegen generate --spec Verification/QuickLook/project.yml --project "$verification_dir" > "$verification_dir/generate.log" 2>&1
  if ! xcodebuild build -project "$verification_dir/FITMapCheck.xcodeproj" -scheme FITMapCheck \
    -destination 'platform=macOS' -derivedDataPath "$verification_dir/DerivedData" \
    -clonedSourcePackagesDirPath "$PWD/.build/SourcePackages" > "$verification_dir/build.log" 2>&1; then
    tail -n 40 "$verification_dir/build.log"
    exit 1
  fi
else
  printf '[%s] Reusing the built Quick Look verification app\n' "$(date '+%H:%M:%S')"
fi
codesign --verify --deep --strict "$host_app"
if [[ ! -d "$preview_extension/Contents/XPCServices/FITMapResources.xpc" ]]; then
  printf 'The verification extension is missing its map-resource helper.\n' >&2
  exit 1
fi
runner_app="$verification_dir/Runner.app"
mkdir -p "$runner_app/Contents/MacOS"
xcrun swiftc Verification/QuickLook/Runner.swift -o "$runner_app/Contents/MacOS/runner"
cat > "$runner_app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.nearfuturelaboratory.fitpreview.mapcheck.verificationrunner</string>
<key>CFBundleExecutable</key><string>runner</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$runner_app" > "$verification_dir/runner-signing.log" 2>&1
"$lsregister" -f "$host_app"
/usr/bin/pluginkit -a "$preview_extension"
/usr/bin/pluginkit -e use -i "$extension_id"
run_id=$(uuidgen)
printf '%s %s' "$run_id" "$1" > "$verification_dir/central.fitmapcheck"
printf '[%s] Checking maps, camera, and terrain in an offscreen Quick Look host\n' "$(date '+%H:%M:%S')"
duration=60
if [[ "$1" == '--public' ]]; then duration=32; fi
"$runner_app/Contents/MacOS/runner" "$verification_dir/central.fitmapcheck" "$duration" > "$verification_dir/runner.log" 2>&1
/usr/bin/log show --last 3m --style json \
  --predicate 'subsystem == "com.nearfuturelaboratory.fitpreview" AND category == "QuickLookVerification"' \
  > "$verification_dir/results.json"
python3 - "$verification_dir/results.json" "$run_id" "$1" <<'PY'
import json, sys
from pathlib import Path
messages = [item.get('eventMessage', '') for item in json.loads(Path(sys.argv[1]).read_text())]
messages = [message for message in messages if 'run=' + sys.argv[2] + ' ' in message]
for message in messages:
    print(message)
expected = ['apple PASS', 'relief-0 PASS', 'relief-camera PASS', 'terrain-steep PASS', 'terrain-long PASS', 'COMPLETE']
expected.append('backgrounds-relief PASS')
if sys.argv[3] == '--live-providers':
    expected.extend(['backgrounds-blackbird PASS', 'backgrounds-satellite PASS'])
    expected.extend(['blackbird-0 PASS', 'blackbird-45 PASS', 'satellite-0 PASS', 'satellite-45 PASS',
                     'terrain-blackbird PASS', 'terrain-satellite PASS'])
missing = [case for case in expected if not any(case in message for message in messages)]
missing += [case for case in ['export-apple PASS', 'export-relief-0 PASS', 'export-terrain-long PASS']
            if not any(case in message for message in messages)]
missing += [message for message in messages if 'export-' in message and ' FAIL' in message]
if missing:
    print('Quick Look verification failed; missing: ' + ', '.join(missing), file=sys.stderr)
    sys.exit(1)
print('Quick Look verification passed; test extension registration will be removed.')
PY
