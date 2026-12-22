# Downloadable builds

## Current downloads

Include all current app features in every test and release download unless Julian explicitly requests an exclusion. Preserve previous prereleases as history.

[1.2 Release 2](https://github.com/bleeckerj/nfl-fit-file-preview/releases/tag/v1.2.0-release.2) ships as a signed, notarized DMG for build 16. [Preview 6](https://github.com/bleeckerj/nfl-fit-file-preview/releases/tag/v1.1.0-preview.6) shipped as a ZIP. Keep it in the release history. For new downloads, verify the signed, stapled DMG and its GitHub checksum before updating the product page or project article.

Run `node prototypes/website-studies/checks/site.mjs` from the repository root after updating the release manifest. The private site checks the app source, package checksum and bundle version. For a DMG it verifies the disk image, the enclosed app, both tickets, the icon and the Applications shortcut. Use a fresh output directory when changing package formats.

## Current source and existing downloads

The current source is version 1.2, build 16. The preview heading follows edits to the route name in Frame & Save. TCX v2 courses support separate tracks, named course points and Finder thumbnails. Settings and the token guide link directly to signup for a free personal Mapbox key and explain usage limits. Finder thumbnails use thinner route lines. The mountain route icon ships as `Sources/App/AppIcon.icns`. Finder rounds the corners of each route thumbnail after FIT Preview fills the entire background. When macOS denies access to a route or PNG destination, the app and Quick Look show recovery steps and offer a retry. The build includes a Quick Look settings shortcut to the welcome window, the FIT Preview menu, and Settings. It includes 9:16 PNG export for Stories, Retina route thumbnails, the interactive chart, both Quick Look extensions, Relief, TCX and KML support, and Terrain with shaded relief and optional satellite imagery. The November 1 development source was version 1.0, build 2.

An earlier prerelease is [`v1.0.0-preview.2`](https://github.com/bleeckerj/nfl-fit-file-preview/releases/tag/v1.0.0-preview.2), published October 25 from `e15e726be2be0273481e52719af31b5788b2b5f6`. It adds GPX support to the original FIT implementation. The earlier `v1.0.0-preview.1` uses the FIT-only source. Their DMGs are Developer ID-signed and not notarized. Each release provides `SourceRevision.txt` and `SHA256SUMS.txt` for its exact package. A local rebuild does not replace those downloads.

Apple Maps, Relief and Terrain work without a Mapbox token. Users can enable Blackbird and Satellite in FIT Preview Settings. Neither build configuration embeds a token.

Run `bash scripts/build-signed.sh Release` for a local universal build under `.build/Signed/Release/current`. The script prepares a sandboxed archive and uses Xcode’s automatic Developer ID export with provisioning updates. Xcode needs the configured team’s signing identity and account. Verify embedded profiles and matching Keychain and preferences groups on the app and preview extension. The thumbnail extension and map helper have no access to those groups. Keep the team, identifiers and access groups stable across updates.

## Prepare a release source snapshot

Build from an immutable Git commit. Xcode signs the app during Developer ID distribution. The DMG packager uses the same identity from the snapshot’s `Configuration/Distribution.xcconfig`. It verifies the Developer ID, team, hardened runtime, secure timestamp, and Apple silicon and Intel slices for the app, both extensions and map-resource helper. Signing credentials stay in the macOS keychain.

Set the intended bundle version metadata, regenerate the Xcode project, and commit those files together. Choose the resulting full published source SHA for packaging.

| Version input | Controls |
| --- | --- |
| `project.yml` and generated Info.plist properties | App, extension, and helper bundle versions; verify the built `CFBundleShortVersionString` and `CFBundleVersion`. |
| `VERSION` argument to `scripts/package-dmg.sh` | Output folder and DMG filename. |

Run from the repository root with the intended source commit and an unused release version. Install dmgbuild 2.0.0 in a local virtual environment for the Finder window layout.

```sh
rev=$(git rev-parse --verify 'FULL_SOURCE_SHA^{commit}')
version=1.2.0-release.2
src="$PWD/.build/DistributionSources/$rev"
out="$PWD/.build/Notarization/$version"
bash scripts/check-download-source.sh "$rev"
mkdir -p "$out" "$PWD/.build/DistributionSources"
mkdir "$src"
git archive "$rev" | tar -x -C "$src"
(cd "$src" && npm ci && npm test && bash scripts/test.sh)
bash "$src/scripts/build-signed.sh" Release "$out" "$PWD/.build/SourcePackages" > "$out/compile.log" 2>&1
bash scripts/submit-app.sh "$version" "$rev"
```

The submission uses Xcode's automatic Developer ID signing and provisioning for the archive. Check the build log for a successful archive and completed entitlements setup. If the local export failed, inspect the error before using direct upload. Wait for Apple to process the submission, then export the notarized app. Retry the export if Apple is still processing it.

```sh
xcodebuild -exportNotarizedApp -archivePath "$out"/export.*/FITPreview.xcarchive -exportPath "$out/notarized"
python3 -m venv .build/dmg-tools
.build/dmg-tools/bin/python -m pip install dmgbuild==2.0.0
bash scripts/package-dmg.sh "$version" "$rev" .build/dmg-tools/bin/dmgbuild
bash scripts/notarize-dmg.sh "$version" FIT-Preview
```

Use an existing, validated notarytool Keychain profile in place of `FIT-Preview` if needed. The notarization script stores the submission ID and result in the build directory, staples Apple's ticket, verifies the mounted app and writes the final checksum. Keep the DMG, `Installation.txt`, `SourceRevision.txt` and `SHA256SUMS.txt` together in `releases/VERSION/`. Check both public links and compare the downloaded bytes with that checksum.

## Release checks

The current app contains four signed components.

| Component | Bundle location |
| --- | --- |
| Host app | `FIT Preview.app` |
| Quick Look extension | `Contents/PlugIns/FITQuickLook.appex` |
| Thumbnail extension | `Contents/PlugIns/FITThumbnails.appex` |
| Map-resource helper | `Contents/PlugIns/FITQuickLook.appex/Contents/XPCServices/FITMapResources.xpc` |

For the Release app, verify the complete signature and inspect every component's identity and runtime flags:

```sh
distribution_app="$out/notarized/FIT Preview.app"
codesign --verify --deep --strict "$distribution_app"
codesign -d --verbose=2 "$distribution_app"
codesign -d --verbose=2 "$distribution_app/Contents/PlugIns/FITQuickLook.appex"
codesign -d --verbose=2 "$distribution_app/Contents/PlugIns/FITThumbnails.appex"
codesign -d --verbose=2 "$distribution_app/Contents/PlugIns/FITQuickLook.appex/Contents/XPCServices/FITMapResources.xpc"
xcrun lipo -archs "$distribution_app/Contents/MacOS/FIT Preview"
xcrun lipo -archs "$distribution_app/Contents/PlugIns/FITQuickLook.appex/Contents/MacOS/FITQuickLook"
xcrun lipo -archs "$distribution_app/Contents/PlugIns/FITThumbnails.appex/Contents/MacOS/FITThumbnails"
xcrun lipo -archs "$distribution_app/Contents/PlugIns/FITQuickLook.appex/Contents/XPCServices/FITMapResources.xpc/Contents/MacOS/FITMapResources"
```

The packager checks all four components for the intended Developer ID team, hardened runtime, timestamp, and advertised architecture slices. Verify the extension's Garmin FIT, OMATA FIT, and GPX declarations, matching bundle build versions, the helper's sandbox/network-client entitlements, and the absence of local token values in the Release configuration.

Inspect the mounted DMG and compare its app with the signed Release build. Complete a clean installation on another Mac, lower/uppercase FIT and GPX previews, update registration, map loading, and the [remaining visual checks](VERIFICATION.md#remaining-visual-acceptance). Intel runtime behavior, minimum-supported macOS runtime behavior, and independent clean-install behavior require separate results. Successful packaging and architecture inspection alone do not establish those results.

The [verification notes](VERIFICATION.md#current-status--november-1-2026) cover an earlier Debug installation.

## Notarization

For the universal ZIP, use Xcode’s Developer ID export with automatic signing and the upload destination. After Apple finishes processing the archive, run `xcodebuild -exportNotarizedApp` on that archive. Verify the stapled ticket with `xcrun stapler validate` and check Gatekeeper with `spctl --assess --type execute --verbose=4`. Package the exported app with `ditto -c -k --sequesterRsrc --keepParent`. Repeat the checks on the app extracted from the ZIP and verify the downloaded file against `SHA256SUMS.txt`.

For a DMG, use an explicitly selected, existing `notarytool` keychain profile to submit the DMG to Apple. Record Apple's submission ID and accepted result, staple the ticket to the DMG, and validate it before describing the download as notarized. Keep the package local until Apple accepts the DMG and both tickets validate.

See [Apple's notarization documentation](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).

## Route examples

`Tools/RouteExamples` renders a complete FIT route using the same decoder and summary formatter as the app. It writes a 1024 × 1280 PNG with Apple Maps attribution, route segments, start and finish markers, and the source filename and summary.

```sh
bash scripts/export-route-example.sh INPUT.fit OUTPUT.png
```

Rendering requests geographic imagery from Apple Maps. Obtain authorization for that destination before using private activity files. The following inspection mode decodes the file locally and exits before requesting any map imagery:

```sh
bash scripts/export-route-example.sh --inspect INPUT.fit
```

The output image belongs in Photarium with its source-file hash and rendering provenance.
