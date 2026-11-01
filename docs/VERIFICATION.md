# Verification record

Verified October 1, 2026, on macOS 27.0.1 with Xcode 27 and Apple Swift 6.4.

- Native host app and embedded Quick Look extension built successfully.
- 23 tests passed, including compressed timestamps, CRC rejection, GPS gaps, summary semantics, cancellation, large recordings, and date-line polyline geometry.
- The real OMATA sample from FitFileMapMaker decoded 6,491 GPS points in approximately one second. The sample remains outside Git; the integration copy lives under ignored `.build/Verification`.
- The installed app at `~/Applications/FIT Preview.app` passed strict code-signature verification.
- The extension is registered and enabled in PlugInKit.
- Live Launch Services resolves `fit`, `FIT`, and the sample file's resource content type to `com.garmin.fit`. Spotlight's older cached metadata initially reported a dynamic identifier.
- A `qlmanage -p` request launched the installed FITQuickLook extension process; runtime logs showed its remote view hosted.
- Property lists, entitlements, shell syntax, documentation prose checks, and staged whitespace checks passed.

## GPX support verification — October 25, 2026

- The host app, extension, and test bundle built successfully with GPX support.
- All 38 tests passed, including 15 GPX tests and the existing real FIT integration sample with 6,491 GPS points.
- GPX tests cover tracks and routes, GPX 1.0 and 1.1 namespaces, uppercase file dispatch, track preference, segment boundaries, missing or invalid coordinates and timestamps, date-line distance, approximate distance formatting, elapsed duration, empty and waypoint-only files, malformed XML, external entity isolation, cancellation, the 100 MB limit, and 25,000 points.
- The updated app was installed at `/Users/julian/Applications/FIT Preview.app`; the previous build was backed up by the installer.
- Strict signature verification passed for the installed app and embedded extension. PlugInKit lists the updated extension as enabled.
- Live Launch Services resolves `fit` and `FIT` to `com.garmin.fit`, and `gpx` and `GPX` to `com.topografix.gpx`.
- The GPX Finder space-bar preview and visible map interactions have not been checked. The visual acceptance items below remain open for both formats.

## Rebuild verification — October 25, 2026

- `bash scripts/build.sh` completed successfully after the GPX and distribution changes.
- `bash scripts/test.sh` passed all 38 tests, including the real FIT integration sample and 15 GPX tests.
- The published `v1.0.0-preview.1` DMG uses the earlier FIT-only source revision `8217a7cc49f09671ac4514cf188a96f52209773f`. The GPX-enabled universal package is `v1.0.0-preview.2`, built from `e15e726be2be0273481e52719af31b5788b2b5f6`; its exact source revision and checksum accompany the download.
- The immutable release source snapshot passed all 38 tests, including the local FIT integration sample.
- The universal Release app and extension passed Developer ID signature verification, contain `arm64` and `x86_64` executables, and use the hardened runtime. The signed DMG passed disk-image verification and a read-only mounted inspection; its embedded extension declares FIT and GPX support.
- DMG SHA-256: `ec6705e8770ab9c06f6c95af5d0f047e175adf1194269881747ec18ea8382670`.
- The rebuilt local Debug app was installed with the previous installation backed up. The downloadable prerelease is not notarized.
- Visible Finder preview behavior remains on the acceptance checklist below.

## Metadata display verification — October 28, 2026

- The full suite passed 55 tests, including the real FIT integration sample. After strengthening native UI coverage, both targeted native tests passed: details disclosure/scrolling/reset at 600 × 480, 900 × 620, and 1200 × 800; and chart drawing for flat and below-sea-level profiles in light and dark appearances.
- Metadata fixtures cover enhanced FIT elevation/speed fallback, supplied-summary precedence, indoor sensors, recording-device selection, invalid sensor values, per-session sensor averages, summary-first timestamp attribution, and avoidance of lap/session double counting.
- GPX fixtures cover selected-track names, document fallback, multiple names, bounded text, CDATA, GPX 1.0, Garmin TrackPointExtension v1/v2 sensors, foreign/nested extension isolation, partial elevation coverage, and 25,000 elevation-bearing points.
- Calculation and presentation tests cover the 3-meter elevation deadband, segment-gap exclusion, valid zero and negative elevations, chart reduction preserving peaks, copyable coordinates, regional length/temperature units, and elapsed-average speed labels.
- The real FIT sample decoded 6,491 GPS points in approximately 1.55 seconds during the final full-suite run.
- The native host app and Quick Look extension built successfully. Strict code-signature verification passed for the local Debug app and embedded extension; this build uses ad hoc signing.
- The command-line route exporter compiled successfully with the new formatter dependency. No map image was exported during this verification.
- Documentation prose checks, shell syntax checks, and whitespace checks passed. Build and test logs remain in the ignored `.build` folder as `metadata-build.log`, `metadata-tests.log`, `metadata-ui-tests.log`, and `metadata-exporter-build.log`.
- The installed app and extension were not replaced. These automated native view checks do not establish Finder-hosted appearance, live basemap behavior, keyboard navigation, or coordinate copying through the system clipboard. The new metadata layout still needs those checks in the installed extension. No servers were started or reused.

## Remaining visual acceptance

The desktop was initially locked. After it became available, concurrent Finder activity prevented completing a controlled Finder space-bar check. The separate CLI preview window also timed out in the accessibility tool. No rendered map screenshot was accepted as verification.

Map imagery, visible route framing and labels, marker placement, pan/zoom, Fit Route, window resizing, rapid file switching, and offline presentation still need hands-on checks in the installed extension. Automated decoding and geometry tests cover the underlying calculations, but they do not establish these visible behaviors.

This is a locally signed development build. Public distribution and independent verification on macOS 15 remain outside the completed checks.

## MapLibre integration, October 28, 2026

The local implementation adds Apple Maps, Blackbird, and Satellite choices and an independent Flat/45° control for MapLibre. Apple Maps remains the initial default. MapLibre GL JS 6.10.0, its worker, CSS, logo, configuration, and license notices are bundled inside the extension and test bundle.

- Three JavaScript tests pass for style-spec validation, provider configuration, and rejection of secret-token configuration.
- All 60 native tests pass. New checks cover date-line serialization, segment gaps, a single-point file switch, 25,000 points, missing configuration, bundled WebKit worker startup, and rapid file/style replacement with 45° tilt.
- XCTest's background WebKit host does not receive display frames. The renderer smoke test injects a timer-driven frame clock only into its test configuration. The production view uses normal WebKit frame scheduling. Initial tests without this test clock timed out before MapLibre's style loaded.
- The canonical Debug app build succeeds. Strict ad hoc signature checks pass for the app and embedded extension, including their generated resources. The existing sandbox and network-client entitlements remain intact.
- A supplemental browser check loaded the bundled worker and local geometry layers without console errors. It did not verify satellite imagery, terrain, buildings, or labels.

No Mapbox token was configured for this run. Live provider access, native request-origin compatibility, provider error/recovery behavior, actual imagery and attribution appearance, and Finder-hosted visual acceptance remain pending. The installed app was not replaced. This build is awaiting UI acceptance; see [the MapLibre acceptance checklist](MAPLIBRE.md).

The diagnostic server `fit-maplibre-review-fd2b8adbb2b3` remains managed by Server Control at `http://127.0.0.1:8856/MapLibre.html`. It serves the web renderer shell, which receives route data from the native host; opening the shell alone does not display a route. Use `serverctl inspect`, `logs`, `restart`, or `stop` with that ID. No other servers were started or reused.

## Development token follow-up, October 28, 2026

Julian authorized reuse of the existing OVERLAND TRACES public token for personal development. The value was copied to the ignored local configuration without modifying the source project or logging the value. Debug builds include it; Release and other non-Debug resource builds omit local credentials. The four JavaScript checks pass, including the Release guard. A Release resource build was inspected and its configuration is empty. The token-enabled Debug app builds successfully. Generated resources are declared as build-phase outputs so Xcode refreshes signatures when configuration changes; strict signature checks passed after both the corrected build and a subsequent incremental rebuild.

Both Blackbird and Satellite loaded in the browser at 45° using the existing 6,491-point verification recording. Browser diagnostics reported loaded imagery and label layers, the worker, and the complete point count. Screenshots were inspected for monochrome versus color imagery, route contrast, labels, start/finish markers, terrain, and provider attribution. These checks do not establish close-zoom building coverage or Finder-hosted behavior.

Automatic approval review blocked a subsequent native live-provider test pending explicit approval for requests based on the recording's geographic area. That test was not run. Native live-provider and Finder acceptance remain pending; the installed app is unchanged. Public MapLibre-enabled releases require end-user token setup rather than Julian's development token.

## 2026-11-01: Quick Look basemap repair

The installed extension matched the local Debug build and contained the network-client entitlement and public Mapbox configuration. Mapbox imagery, OpenFreeMap labels, and Mapterhorn terrain metadata each returned HTTP 200. No token or provider restrictions were changed.

Finder-hosted Apple Maps logged permission failures reading its tile-resource manifest and displayed a grid while drawing the route. Apple has documented this Quick Look behavior and suggested [MKMapSnapshotter as a workaround](https://developer.apple.com/forums/thread/766615). Apple Maps now uses snapshots with native route drawing, start/finish markers, drag-to-pan, scroll/pinch zoom, zoom buttons, and Fit Route. Requests are canceled when superseded or reset and have a 20-second failure timeout.

MapLibre now gives each requested animation frame a 50 ms timer fallback. A native frame cancels its timer, and a fallback frame cancels its native request. This supports remote Quick Look views that WebKit treats as hidden. The native worker test now exercises the production clock without an injected test clock. Diagnostics expose error names, source IDs, status codes, and visibility without retaining provider request URLs or tokens.

Seven JavaScript checks and the complete 63-test native suite passed. Live native smoke checks using a fixed public-landmark route loaded Apple Maps snapshots and both Satellite and Blackbird imagery. Both MapLibre styles reported loaded maps, route layers, active workers, and no source failures while document visibility was hidden. The temporary live checks and their logs are retained under ignored `.build/Verification`; the regular regression suite does not require a live-provider token.

A Finder check confirmed Apple basemap imagery in the installed extension and exposed drawing outside the map bounds and route clipping after a preview resize. Drawing is now clipped to the map view, and an overview refits when resized until the user pans or zooms. Eight targeted native checks passed after this correction, including the new endpoint-containment resize test. Final Finder verification of this correction and both MapLibre styles remains pending while Finder is in use.

The installer verifies the copied app, backs up the previous installation, removes registered copies from this project's build folders, registers the app in `~/Applications`, resets Quick Look, and reads back the active registration. The first repaired installation reduced six registrations to the single installed extension. Build files and previous app backups are preserved. This work does not replace a downloadable release.
