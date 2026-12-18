# Downloadable builds

## Current downloads

Include all current app features in every test and release download unless Julian explicitly requests an exclusion. Preserve previous prereleases as history.

The [GitHub prerelease](https://github.com/bleeckerj/nfl-fit-file-preview/releases/tag/v1.1.0-preview.6) and the private test website use the same ZIP from `releases/1.1.0-preview.6/`. Apple notarized the app in this ZIP. For a new build, verify its signatures, architectures and bundled resources, then update `prototypes/website-studies/release.js` with the version, build and verified SHA-256. Keep the ZIP, `SourceRevision.txt` and `SHA256SUMS.txt` together in the ignored release folder.

Run `node prototypes/website-studies/build.mjs` from the repository root. The build verifies the source revision, package checksum and app version before it copies the ZIP into `.build/FITWebsite/` for local and LAN testing. Server Control excludes ZIPs from remote previews. Test both download links against the release checksum.

## Current source and existing downloads

The current source is version 1.1, build 11. Finder rounds the corners of each route thumbnail after FIT Preview fills the entire background. When macOS denies access to a route or PNG destination, the app and Quick Look show recovery steps and offer a retry. The build includes a Quick Look settings shortcut to the welcome window, the FIT Preview menu, and Settings. It includes 9:16 PNG export for Stories, Retina route thumbnails, the interactive chart, both Quick Look extensions, Relief, TCX and KML support, and Terrain with shaded relief and optional satellite imagery. The November 1 development source was version 1.0, build 2.

An earlier prerelease is [`v1.0.0-preview.2`](https://github.com/bleeckerj/nfl-fit-file-preview/releases/tag/v1.0.0-preview.2), published October 25 from `e15e726be2be0273481e52719af31b5788b2b5f6`. It adds GPX support to the original FIT implementation. The earlier `v1.0.0-preview.1` uses the FIT-only source. Their DMGs are Developer ID-signed and not notarized. Each release provides `SourceRevision.txt` and `SHA256SUMS.txt` for its exact package. A local rebuild does not replace those downloads.

Apple Maps, Relief and Terrain work without a Mapbox token. Users can enable Blackbird and Satellite in FIT Preview Settings. Neither build configuration embeds a token.

Run `bash scripts/build-signed.sh Release` for a local universal build under `.build/Signed/Release/current`. The script prepares a sandboxed archive and uses Xcode’s automatic Developer ID export with provisioning updates. Xcode needs the configured team’s signing identity and account. Verify embedded profiles and matching Keychain and preferences groups on the app and preview extension. The thumbnail extension and map helper have no access to those groups. Keep the team, identifiers and access groups stable across updates.

## Prepare a release source snapshot

The DMG packager builds an immutable Git commit and signs the app and disk image with the Developer ID configured in that snapshot's `Configuration/Distribution.xcconfig`. It verifies the Developer ID, team, hardened runtime, secure timestamp, and Apple silicon and Intel slices for the app, both extensions and map-resource helper. Signing credentials stay in the macOS keychain.

Set the intended bundle version metadata, regenerate the Xcode project, and commit those files together. Choose the resulting full published source SHA for packaging.

| Version input | Controls |
| --- | --- |
| `project.yml` and generated Info.plist properties | App, extension, and helper bundle versions; verify the built `CFBundleShortVersionString` and `CFBundleVersion`. |
| `VERSION` argument to `scripts/package-dmg.sh` | Output folder and DMG filename. |

Run from the repository root, replacing `FULL_PUBLISHED_COMMIT_SHA` and the example package version:

```sh
distribution_source_commit=$(git rev-parse --verify 'FULL_PUBLISHED_COMMIT_SHA^{commit}') || exit 1
distribution_source_root="$PWD/.build/DistributionSources/$distribution_source_commit"

if [ ! -d "$distribution_source_root" ]; then
  mkdir -p "$distribution_source_root"
  git archive "$distribution_source_commit" | tar -x -C "$distribution_source_root"
fi

(
  cd "$distribution_source_root"
  npm ci
)

bash scripts/package-dmg.sh "${new_release_version:?Set an unused release version}" "$distribution_source_commit"
```

The immutable snapshot needs its own Node dependencies because the map-resource build phase runs there. The packager can create the Git archive, but it currently does not run `npm ci`; prepare that snapshot first as shown above. Garmin dependencies are resolved through Swift Package Manager. Do not add local Debug token configuration to a release snapshot.

Source snapshots live under ignored `.build/DistributionSources`; the signed Release build uses `.build/DistributionDerivedData`. Concurrent working-tree edits are excluded from the app's source snapshot. Run the selected snapshot's native and JavaScript suites before packaging.

The durable output folder is `releases/VERSION/`. It contains the DMG, installation instructions, `SourceRevision.txt`, and `SHA256SUMS.txt`. Existing DMGs are never overwritten. Keep the checksum file with the exact final DMG; regenerate it after any notarization stapling step.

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
distribution_app="$PWD/.build/Notarization/1.1.0-preview.6/notarized/FIT Preview.app"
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

For a DMG, use an explicitly selected, existing `notarytool` keychain profile to submit the DMG to Apple. Record Apple's submission ID and accepted result, staple the ticket to the DMG, and validate it before describing the download as notarized. Without that result, label the release as a development prerelease that is Developer ID-signed and not notarized.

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
