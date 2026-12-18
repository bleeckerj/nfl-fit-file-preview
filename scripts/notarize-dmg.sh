#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:?Supply a release version}"
profile="${2:?Supply a notarytool Keychain profile name}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[a-z0-9.]+)?$ ]] || exit 2
layout_python="${3:-$PWD/.build/dmg-tools/bin/python}"
root="$PWD/releases/$version"
asset="FIT-Preview-$version-universal.dmg"
image="$root/$asset"
notary="$PWD/.build/Notarization/$version"
submission="$notary/dmg-submission.json"
revision=$(cat "$root/SourceRevision.txt")
bash scripts/check-download-source.sh "$revision"
test ! -e "$root/SHA256SUMS.txt"
marketing=$(sed -n "s/.*MARKETING_VERSION: '\(.*\)'/\1/p" project.yml)
build=$(sed -n "s/.*CURRENT_PROJECT_VERSION: '\(.*\)'/\1/p" project.yml)
bash scripts/verify-dmg.sh "$image" "$marketing" "$build" --before-submission "$layout_python"
if [[ ! -s "$submission" ]]; then
  xcrun notarytool submit "$image" --keychain-profile "$profile" --output-format json > "$submission"
fi
id=$(plutil -extract id raw "$submission")
printf 'Waiting for Apple submission %s\n' "$id"
xcrun notarytool wait "$id" --keychain-profile "$profile" --output-format json > "$notary/dmg-status.json"
test "$(plutil -extract status raw "$notary/dmg-status.json")" = Accepted
xcrun stapler staple "$image"
bash scripts/verify-dmg.sh "$image" "$marketing" "$build" --stapled "$layout_python"
bash scripts/check-download-source.sh "$revision"
(cd "$root" && shasum -a 256 "$asset" > SHA256SUMS.txt && shasum -a 256 -c SHA256SUMS.txt)
