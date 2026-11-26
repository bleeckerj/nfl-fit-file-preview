# Verification results

## Version 1.1, build 3

- 78 native tests and 21 JavaScript tests passed. Native coverage includes the chart, parser and file-type checks, and an offline thumbnail pixel test.
- The isolated macOS Quick Look host loaded Apple Maps and Relief from public providers, verified Relief orbit and reset, and rendered Terrain for steep and long routes. The checks exercised the chart marker and terrain height at 2×.
- The local Release app and its embedded components were built for Apple silicon and Intel. The Developer ID signatures verified and the Release map token configuration was empty.
- The desktop Finder and system thumbnail checks remain open for the signed Release app. The isolated Quick Look host verifies renderers through the extension host.

## Current status — November 1, 2026

The installed development app is version 1.0, build 2, at `/Users/julian/Applications/FIT Preview.app`. The user confirmed the preview was working after the basemap and file-type registration corrections. Testing was performed on the development Mac running macOS 27.0.1 with Xcode 27.

| Check | Latest result |
| --- | --- |
| Native suite | 69 tests passed, including the system-preferred FIT/GPX type regression. |
| JavaScript suite | 16 tests passed for styles, token guards, scheduling, resource handling, and diagnostic redaction. |
| Genuine offscreen Quick Look renderer | Five checks passed: Apple snapshot completion and Blackbird/Satellite at Flat and 45°. |
| Satellite textures | Each MapLibre style loaded 8 at Flat and 21 at 45°, with route layers, nonempty viewports, and no source failures. |
| FIT/GPX registration | Garmin FIT, OMATA FIT, and GPX are declared; lowercase and uppercase preferred-type checks passed. |
| Installed package | Ad hoc signatures verified; installed app, extension, and helper use build 2. The user confirmed the repaired preview was working. |
| Published download | The October 25 `v1.0.0-preview.2` package remains the existing prerelease; its source differs from the current development build. See [distribution status](DISTRIBUTION.md#current-source-and-existing-downloads). |

The live renderer fixture uses fixed public Central Park geometry and a test-only `fitmapcheck` document type. The native type regression separately checks macOS's preferred FIT/GPX identifiers against the built extension. These checks cover different stages of preview delivery. The user's confirmation supplies Finder acceptance of the installed correction; the complete interaction and cross-platform matrix below still needs separate results.

## Remaining visual acceptance

The installed preview is confirmed working. Continue the following checks before expanding the acceptance claim or distributing a new release:

- Full-route framing, segment gaps, start/finish markers, labels, and readable attribution in each style.
- Pan, zoom, Fit Route, tilt/rotation, keyboard interaction, and resizing at small and large window sizes.
- Rapid file/style switches and recovery from interrupted or terminated WebKit processes.
- Details scrolling, selectable coordinates, and copying through the system clipboard.
- Missing/rejected tokens, offline imagery status, and reconnection recovery.
- Building coverage at close zoom and terrain appearance at 45°.
- Clean installation and updates on another Mac, Intel runtime behavior, and the advertised minimum macOS version.
- Developer ID/hardened-runtime checks for all three current components, notarization, and stapling for a new public package.

## Verification history

The dated entries below preserve the state of each earlier check, including failures and work that was still pending at that point. Use the current summary above for the latest status.

### Original FIT verification — October 1, 2026

Verified October 1, 2026, on macOS 27.0.1 with Xcode 27 and Apple Swift 6.4.

- Native host app and embedded Quick Look extension built successfully.
- 23 tests passed, including compressed timestamps, CRC rejection, GPS gaps, summary semantics, cancellation, large recordings, and date-line polyline geometry.
- The real OMATA sample from FitFileMapMaker decoded 6,491 GPS points in approximately one second. The sample remains outside Git; the integration copy lives under ignored `.build/Verification`.
- The installed app at `~/Applications/FIT Preview.app` passed strict code-signature verification.
- The extension is registered and enabled in PlugInKit.
- Live Launch Services resolves `fit`, `FIT`, and the sample file's resource content type to `com.garmin.fit`. Spotlight's older cached metadata initially reported a dynamic identifier.
- A `qlmanage -p` request launched the installed FITQuickLook extension process; runtime logs showed its remote view hosted.
- Property lists, entitlements, shell syntax, documentation prose checks, and staged whitespace checks passed.

### GPX support verification — October 25, 2026

- The host app, extension, and test bundle built successfully with GPX support.
- All 38 tests passed, including 15 GPX tests and the existing real FIT integration sample with 6,491 GPS points.
- GPX tests cover tracks and routes, GPX 1.0 and 1.1 namespaces, uppercase file dispatch, track preference, segment boundaries, missing or invalid coordinates and timestamps, date-line distance, approximate distance formatting, elapsed duration, empty and waypoint-only files, malformed XML, external entity isolation, cancellation, the 100 MB limit, and 25,000 points.
- The updated app was installed at `/Users/julian/Applications/FIT Preview.app`; the previous build was backed up by the installer.
- Strict signature verification passed for the installed app and embedded extension. PlugInKit lists the updated extension as enabled.
- Live Launch Services resolves `fit` and `FIT` to `com.garmin.fit`, and `gpx` and `GPX` to `com.topografix.gpx`.
- The GPX Finder space-bar preview and visible map interactions have not been checked. The visual acceptance items below remain open for both formats.

### Rebuild verification — October 25, 2026

- `bash scripts/build.sh` completed successfully after the GPX and distribution changes.
- `bash scripts/test.sh` passed all 38 tests, including the real FIT integration sample and 15 GPX tests.
- The published `v1.0.0-preview.1` DMG uses the earlier FIT-only source revision `8217a7cc49f09671ac4514cf188a96f52209773f`. The GPX-enabled universal package is `v1.0.0-preview.2`, built from `e15e726be2be0273481e52719af31b5788b2b5f6`; its exact source revision and checksum accompany the download.
- The immutable release source snapshot passed all 38 tests, including the local FIT integration sample.
- The universal Release app and extension passed Developer ID signature verification, contain `arm64` and `x86_64` executables, and use the hardened runtime. The signed DMG passed disk-image verification and a read-only mounted inspection; its embedded extension declares FIT and GPX support.
- DMG SHA-256: `ec6705e8770ab9c06f6c95af5d0f047e175adf1194269881747ec18ea8382670`.
- The rebuilt local Debug app was installed with the previous installation backed up. The downloadable prerelease is not notarized.
- Visible Finder preview behavior remains on the acceptance checklist below.

### Metadata display verification — October 28, 2026

- The full suite passed 55 tests, including the real FIT integration sample. After strengthening native UI coverage, both targeted native tests passed: details disclosure/scrolling/reset at 600 × 480, 900 × 620, and 1200 × 800; and chart drawing for flat and below-sea-level profiles in light and dark appearances.
- Metadata fixtures cover enhanced FIT elevation/speed fallback, supplied-summary precedence, indoor sensors, recording-device selection, invalid sensor values, per-session sensor averages, summary-first timestamp attribution, and avoidance of lap/session double counting.
- GPX fixtures cover selected-track names, document fallback, multiple names, bounded text, CDATA, GPX 1.0, Garmin TrackPointExtension v1/v2 sensors, foreign/nested extension isolation, partial elevation coverage, and 25,000 elevation-bearing points.
- Calculation and presentation tests cover the 3-meter elevation deadband, segment-gap exclusion, valid zero and negative elevations, chart reduction preserving peaks, copyable coordinates, regional length/temperature units, and elapsed-average speed labels.
- The real FIT sample decoded 6,491 GPS points in approximately 1.55 seconds during the final full-suite run.
- The native host app and Quick Look extension built successfully. Strict code-signature verification passed for the local Debug app and embedded extension; this build uses ad hoc signing.
- The command-line route exporter compiled successfully with the new formatter dependency. No map image was exported during this verification.
- Documentation prose checks, shell syntax checks, and whitespace checks passed. Build and test logs remain in the ignored `.build` folder as `metadata-build.log`, `metadata-tests.log`, `metadata-ui-tests.log`, and `metadata-exporter-build.log`.
- The installed app and extension were not replaced. These automated native view checks do not establish Finder-hosted appearance, live basemap behavior, keyboard navigation, or coordinate copying through the system clipboard. The new metadata layout still needs those checks in the installed extension. No servers were started or reused.

### MapLibre integration, October 28, 2026

The local implementation adds Apple Maps, Blackbird, and Satellite choices and an independent Flat/45° control for MapLibre. Apple Maps remains the initial default. MapLibre GL JS 6.10.0, its worker, CSS, logo, configuration, and license notices are bundled inside the extension and test bundle.

- Three JavaScript tests pass for style-spec validation, provider configuration, and rejection of secret-token configuration.
- All 60 native tests pass. New checks cover date-line serialization, segment gaps, a single-point file switch, 25,000 points, missing configuration, bundled WebKit worker startup, and rapid file/style replacement with 45° tilt.
- XCTest's background WebKit host does not receive display frames. The renderer smoke test injects a timer-driven frame clock only into its test configuration. The production view uses normal WebKit frame scheduling. Initial tests without this test clock timed out before MapLibre's style loaded.
- The canonical Debug app build succeeds. Strict ad hoc signature checks pass for the app and embedded extension, including their generated resources. The existing sandbox and network-client entitlements remain intact.
- A supplemental browser check loaded the bundled worker and local geometry layers without console errors. It did not verify satellite imagery, terrain, buildings, or labels.

No Mapbox token was configured for this run. Live provider access, native request-origin compatibility, provider error/recovery behavior, actual imagery and attribution appearance, and Finder-hosted visual acceptance remain pending. The installed app was not replaced. This build is awaiting UI acceptance; see [the MapLibre acceptance checklist](MAPLIBRE.md).

That diagnostic run used Server Control registration `fit-maplibre-review-fd2b8adbb2b3` at `http://127.0.0.1:8856/MapLibre.html`. It served the web renderer shell, with route data supplied by the native host. This is a historical test address; inspect the registry before considering reuse. The installed app bundles its renderer and needs no local preview server.

### Development token follow-up, October 28, 2026

Julian authorized reuse of the existing OVERLAND TRACES public token for personal development. The value was copied to the ignored local configuration without modifying the source project or logging the value. Debug builds include it; Release and other non-Debug resource builds omit local credentials. The four JavaScript checks pass, including the Release guard. A Release resource build was inspected and its configuration is empty. The token-enabled Debug app builds successfully. Generated resources are declared as build-phase outputs so Xcode refreshes signatures when configuration changes; strict signature checks passed after both the corrected build and a subsequent incremental rebuild.

Both Blackbird and Satellite loaded in the browser at 45° using the existing 6,491-point verification recording. Browser diagnostics reported loaded imagery and label layers, the worker, and the complete point count. Screenshots were inspected for monochrome versus color imagery, route contrast, labels, start/finish markers, terrain, and provider attribution. These checks do not establish close-zoom building coverage or Finder-hosted behavior.

Automatic approval review blocked a subsequent native live-provider test pending explicit approval for requests based on the recording's geographic area. That test was not run. Native live-provider and Finder acceptance remain pending; the installed app is unchanged. Public MapLibre-enabled releases require end-user token setup rather than Julian's development token.

### 2026-11-01: Quick Look basemap repair

The installed extension matched the local Debug build and contained the network-client entitlement and public Mapbox configuration. Mapbox imagery, OpenFreeMap labels, and Mapterhorn terrain metadata each returned HTTP 200. No token or provider restrictions were changed.

Finder-hosted Apple Maps logged permission failures reading its tile-resource manifest and displayed a grid while drawing the route. Apple has documented this Quick Look behavior and suggested [MKMapSnapshotter as a workaround](https://developer.apple.com/forums/thread/766615). Apple Maps now uses snapshots with native route drawing, start/finish markers, drag-to-pan, scroll/pinch zoom, zoom buttons, and Fit Route. Requests are canceled when superseded or reset and have a 20-second failure timeout.

MapLibre now gives each requested animation frame a 50 ms timer fallback. A native frame cancels its timer, and a fallback frame cancels its native request. This supports remote Quick Look views that WebKit treats as hidden. The native worker test now exercises the production clock without an injected test clock. Diagnostics expose error names, source IDs, status codes, and visibility without retaining provider request URLs or tokens.

Seven JavaScript checks and the complete 63-test native suite passed. Live native smoke checks using a fixed public-landmark route loaded Apple Maps snapshots and both Satellite and Blackbird imagery. Both MapLibre styles reported loaded maps, route layers, active workers, and no source failures while document visibility was hidden. The temporary live checks and their logs are retained under ignored `.build/Verification`; the regular regression suite does not require a live-provider token.

A Finder check confirmed Apple basemap imagery in the installed extension and exposed drawing outside the map bounds and route clipping after a preview resize. Drawing is now clipped to the map view, and an overview refits when resized until the user pans or zooms. Eight targeted native checks passed after this correction, including the new endpoint-containment resize test. Final Finder verification of this correction and both MapLibre styles remains pending while Finder is in use.

The installer verifies the copied app, backs up the previous installation, removes registered copies from this project's build folders, registers the app in `~/Applications`, resets Quick Look, and reads back the active registration. The first repaired installation reduced six registrations to the single installed extension. Build files and previous app backups are preserved. This work does not replace a downloadable release.

### 2026-11-01: Finder-only imagery failure follow-up

Julian's subsequent Finder screenshot showed working labels, route geometry, and markers over a black background, with the imagery-unavailable message. The first repair did not resolve Blackbird or Satellite imagery in Finder.

After explicit authorization, direct checks with the existing public Mapbox token received HTTP 200 for imagery metadata and world overview JPEG tiles from both configured tile hosts. The image responses included `Access-Control-Allow-Origin: *`. Installed and native-test configuration hashes matched, as did their generated HTML hashes. The running Finder extension had been launched after the earlier installation.

Stricter native checks using the fixed Central Park test area loaded eight satellite textures for each style at zoom 13.304 in an 800 by 500 CSS-pixel viewport. Both styles had no source failures. These checks establish actual raster loading in the standalone native test context. They do not establish Finder-hosted imagery loading. The source and log are retained under ignored `.build/Verification/LiveRasterDiagnosticTests.swift` and `.build/Verification/live-raster-check.log`.

The diagnostic build adds bounded, sanitized source and policy failures, loaded-texture and viewport counts, specific HTTP status messages when available, and native `MapImagery` log events. Ten JavaScript checks, the native worker regression, and the stricter live raster check passed. Diagnostics tests exclude tokens and request URLs and reject empty viewports or metadata-only success.

The diagnostic build was installed and registered successfully at 7:39 a.m. Pacific. A fresh Finder preview at 7:58 a.m. reported status zero for Mapbox and Mapterhorn, a nonempty viewport, working route layers, and zero satellite textures. Status zero means there was no HTTP response. WebKit's network-process log showed `BlockNetworkAccess` enabled and TCP connections denied with `Operation not permitted`.

An offscreen `QLPreviewView` fixture reproduced the failure under a separate test-only document type. It uses a fixed Central Park route and never reads a private recording. A direct native URLSession request inside that Quick Look extension also failed with NSURLErrorDomain -1003. The same request through a separately sandboxed, embedded XPC helper returned HTTP 200. Adding a network-client entitlement to the containing test app did not resolve the extension's direct requests.

The production repair adds `FITMapResources.xpc` and a MapLibre resource protocol. The helper fetches approved provider resources and returns their bytes over an authenticated local connection. The Quick Look extension and containing app keep their existing entitlements. The helper has the standard app-sandbox and network-client entitlements; no sandbox exceptions, ATS exceptions, or system security changes are used. Direct standalone WebKit loading remains available when the helper is absent from a unit-test bundle.

At 8:46 a.m. Pacific, the repeatable offscreen Quick Look fixture completed all five checks: Apple Maps returned its snapshot, Blackbird and Satellite each loaded eight satellite textures in Flat mode and 21 at 45°. Every MapLibre case had a nonempty viewport, loaded route layers, and no source failures. The fixture used the production preview and networking sources with the original parent-app and extension entitlements. Its generated HTML and configuration hashes matched the final production app. The test-only extension registration was removed after the run. Results are retained under `.build/QuickLookVerification/results.json` and `.build/Verification/quicklook-live-verification.log`.

All 68 native tests and 16 JavaScript tests passed. These include signed-peer requirement parsing, allowed and rejected provider URLs, cancellation of superseded requests, byte-exact resource decoding, diagnostic redaction, and native route rendering. A custom-protocol diagnostic regression prevents encoded request addresses from appearing as hostnames. The final build reported `BUILD SUCCEEDED`, and both signed app bundles passed deep, strict verification. Xcode's command process remained in an exiting state after reporting success; its task-owned shell wrapper was stopped after the built app was verified.

Run `bash scripts/verify-quicklook.sh --live-providers` to repeat the live test. This builds a separate test app under `.build/QuickLookVerification`, registers only the `fitmapcheck` document type, runs a 60-second offscreen host without desktop input, and removes the test registration. `--reuse-build` reuses an existing signed fixture build. This check requires the ignored Debug public-token configuration and contacts providers for a fixed Central Park area. It does not open a private FIT or GPX file. Manual Finder checks of the complete interaction list remain separate from these rendering checks.

The repaired app was installed at `/Users/julian/Applications/FIT Preview.app` at 8:47:58 a.m. PST. The installed extension executable, debug library, helper executable, generated HTML, and configuration matched the verified build. Deep, strict code-signature verification passed. Quick Look reported one active production registration at that app path, with no running older FITQuickLook process. The preceding installation is preserved under `.build/PreviousInstalls/install.8l31K5/FIT Preview.app`.

### 2026-11-01: Generic-icon preview correction

Finder subsequently showed its generic file overview. macOS preferred `com.omata.utility-app.fit` for `.fit` and `.FIT`, while the extension supported only `com.garmin.fit`. The OMATA type conforms to `public.data`, not Garmin's type. GPX resolved to the already-supported `com.topografix.gpx`.

The app now imports both FIT identifiers, advertises both in its document types, and supports both in its Quick Look extension. The Viewer role and Alternate handler rank remain in place. Installation registers the final app after removing stale build registrations, preserving the final type declarations. Build 2 is explicitly expanded into the app, extension, and helper metadata. Preview lifecycle logging retains only file extension, request generation, point count, and error domain/code.

All 69 native tests passed. The added regression compares the built extension's supported types with macOS's preferred types for lowercase and uppercase FIT/GPX extensions. The production rebuild and installation succeeded, and the installed bundle reported build 2 with all three supported identifiers. Julian confirmed the preview was working. That confirmation supplies the Finder acceptance for this correction; the attempted automated native-window inspection timed out. Temporary verification files remain under ignored `.build/InstalledPreviewCheck`.
