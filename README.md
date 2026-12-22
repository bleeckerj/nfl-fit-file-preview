# FIT Preview

FIT Preview shows FIT, GPX, TCX and KML routes in Finder on Apple silicon and Intel Macs running macOS 15 or later. Press Space to explore maps, terrain and ride data. Use Frame & Save to export a PNG.

## Download and install

[Download FIT Preview 1.2 Release 2 for Mac](https://github.com/bleeckerj/nfl-fit-file-preview/releases/download/v1.2.0-release.2/FIT-Preview-1.2.0-release.2-universal.dmg) · [Release notes and checksum](https://github.com/bleeckerj/nfl-fit-file-preview/releases/tag/v1.2.0-release.2)

Build 16 runs on Apple silicon and Intel Macs with macOS 15 or later. I signed the app and disk image with a Developer ID certificate. Apple notarized both.

1. Open the DMG and drag **FIT Preview** into **Applications**.
2. Open FIT Preview and click **Open Quick Look Settings**. Enable **FIT Route Preview** and **FIT Route Thumbnails**. You can quit the app. Leave it in Applications.
3. In Finder, select a FIT, GPX, TCX or KML file and press **Space**. Press **Space** again to close the preview.

If Finder shows a generic icon, open **System Settings → General → Login Items & Extensions → Quick Look** and check both extensions. If macOS blocks the app, see [Apple’s guide to opening downloaded apps](https://support.apple.com/en-us/102445).

### Gravel Mob around Ojai

Open the GPX file in Finder with **Space** and choose **Relief**. The cyan line follows the route through the mountains around Ojai.

![The Gravel Mob route circles Ojai on a grayscale relief map, with the elevation profile below.](https://imagedelivery.net/gaLGizR3kCgx5yRLtiRIOw/48c559c7-80d9-46ee-56e2-81ef22067400/full)

<p align="center">
  <img alt="Platform: macOS 15 or later" src="https://img.shields.io/badge/macOS-15%2B-1263ff?style=flat-square" />
  <img alt="Native AppKit and MapKit interface" src="https://img.shields.io/badge/native-AppKit%20%2B%20MapKit-081b41?style=flat-square" />
  <img alt="FIT and GPX decoded locally" src="https://img.shields.io/badge/FIT%20%2B%20GPX-decoded%20locally-00895c?style=flat-square" />
  <img alt="Notarized release" src="https://img.shields.io/badge/status-notarized%20release-ff675c?style=flat-square" />
</p>

FIT Preview reads route files on your Mac and opens them on Apple Maps in Quick Look. Tilt and rotate the map or switch to Terrain for a 3D model of the ground around a route. Finder can also show offline route thumbnails. [Map and terrain setup](docs/MAPLIBRE.md)

## What appears in the preview

| Feature | Behavior |
| --- | --- |
| **Geographic route overview** | Frames the complete recorded route with margin, including routes crossing the international date line. |
| **Interactive map** | Drag to pan and scroll to zoom. Use **Tilt** or ⌘-drag up and down to tilt. Rotate with the arrows, Control-scroll, or Option-scroll. **Fit Route** restores the flat, north-up overview. |
| **Basemap choices** | Apple Maps and public Relief. Verify your own Mapbox public token in Settings to enable Blackbird and Satellite. |
| **File compatibility** | FIT activities and courses, GPX tracks and routes, TCX v2 activities and courses with named course points, and KML lines and named placemarks. |
| **Start and finish** | Markers identify the first and last valid GPS positions. |
| **Recorded summary** | Shows available date, distance, and time. GPX distance is approximate and GPX duration is labeled Elapsed. |
| **Route metadata** | Shows stored route names, ascent/descent, elevation range, activity type, and source/device information when available. |
| **Interactive chart** | Switch among available elevation, power, and heart-rate samples. Scrub by distance on routes or elapsed time for indoor activities. Click to pin a reading. |
| **Terrain** | Drag, Control-scroll, or Option-scroll to rotate. Shift-drag or right-drag to pan and scroll or pinch to zoom. The route and chart marker follow the surface as you adjust height. |
| **Finder thumbnails** | Route outlines are drawn locally, including offline. |
| **Expandable details** | Select **Show details** for copyable start/finish coordinates, stored descriptions, sensor summaries, and session details. |
| **GPS gaps and pauses** | Missing positions, FIT timer stops and session boundaries, and GPX track segments remain separate. |
| **Files without GPS** | Displays an explanation and any available summary, including indoor activities and settings files. |
| **Invalid files** | Displays a readable error for unreadable, malformed, or oversized recordings. |

## Build from source

These instructions are for developers building FIT Preview 1.2.

### Build requirements

- macOS 15 or later.
- Xcode with Swift 6 package support; development was verified with Xcode 27 on macOS 27.0.1.
- Node.js 22 or later and `npm ci` for the bundled MapLibre resources.
- Network access for initial dependency downloads and map imagery.
- The signed installer requires the project’s Developer ID identity and a provisioned Xcode account. For local development without that identity, run `bash scripts/build.sh` to build an ad hoc app with token-free maps.

```sh
npm ci
bash scripts/build-signed.sh Debug
bash scripts/install.sh
```

Run these commands from the repository root. If FIT Preview is already installed, use `bash scripts/install.sh --update`. You can also open [FITPreview.xcodeproj](FITPreview.xcodeproj) in Xcode and build the **FITPreview** scheme. Garmin's FIT SDK version and the resolved dependencies are pinned in the project and package lockfile. Optional MapLibre setup is described in [the map guide](docs/MAPLIBRE.md#local-configuration-and-build).

## Using FIT Preview 1.2

### Preview a recording

1. Open **FIT Preview.app** from Applications. Click **Open Quick Look Settings…** and turn on **FIT Route Preview** and **FIT Route Thumbnails**. You can quit the app. Keep it in Applications.
2. Select a FIT, GPX, TCX, or KML file in Finder.
3. Press **space** to open Quick Look.
4. Scrub the chart or explore the map and Terrain. Press **space** again to close the preview.

If Finder shows a generic file icon, use [the troubleshooting steps below](#troubleshooting). The current extension recognizes both Garmin and OMATA FIT identifiers.

### Follow a climb on the map

In `WildernessRoute.gpx`, move the pointer along the elevation profile to mile 47.2. The marker on the map follows the pointer. Click to pin the reading, then switch to **Power** or **Heart Rate** to compare the readings at the same point.

![Quick Look shows a marker on WildernessRoute.gpx at mile 47.2 and a matching cursor on the elevation profile.](https://imagedelivery.net/gaLGizR3kCgx5yRLtiRIOw/ecbdb34f-3a1f-437a-f5ae-df49560eaa00/full)

### If macOS denies access to a route or PNG

You can start using FIT Preview without granting access to entire folders. If a route won’t open or a PNG won’t save because of a permission error, FIT Preview shows the filename and folder.

If you see **Open Files & Folders Settings…**, click it. Under **Privacy & Security → Files & Folders**, allow FIT Preview to use just the folder or drive you need, if listed. Return to the preview and click **Try Again**.

If there’s no switch for that location, choose **File → Open** in FIT Preview and select the route again. For a PNG, **Try Again** reopens the save dialog with your filename so you can choose another folder. For ordinary file permissions, check **File → Get Info → Sharing & Permissions** in Finder.

### Enable Blackbird and Satellite

Open **FIT Preview → Settings…** (⌘,) or choose **Mapbox Settings…** from the Map or Terrain menu. If Finder blocks the shortcut, open FIT Preview from Applications. macOS System Settings controls whether Quick Look extensions are enabled.

1. Click **How do I get a token?** for instructions. [Sign up for a free personal Mapbox key](https://account.mapbox.com/auth/signup/) or open [Access tokens](https://console.mapbox.com/account/access-tokens/) and copy your public token starting with `pk.` [Free usage limits apply](https://www.mapbox.com/pricing/).
2. Paste the token in the masked field. **Test Connection** checks a fixed satellite tile without sending your route. Choose **Save** after the test succeeds.
3. Look for **Mapbox verified** in either menu. You can quit FIT Preview and continue in Finder.
4. To change the saved token, test a new one and choose **Replace**. A failed test leaves the previous token intact. **Remove** deletes the local copy. Revoke the token separately in your Mapbox account if needed.

**Support FIT Preview** includes an optional Ko-fi link and a project link. Both open in your default browser. All features work independently of tips.

### Frame a map or terrain model and save a PNG

In Finder, press Space on a route file. Choose **Frame & Save** to keep working in Quick Look. To open the original file in the standalone editor, click **Open with FIT Preview** below **Frame & Save**. This button works even when Finder lists a different app in its toolbar. The editor starts with a fresh view of the route.

1. Choose **Map** or **Terrain** and set the camera. Use **Fit Route** or **Reset View** to restore the overview.
2. Choose **16:9**, **5:4**, **4:5** or **9:16**. For Instagram Stories, **9:16** selects **Whole image** automatically. The PNG stays at **1080 × 1920 px** with any combination of details. Choose **View** if you want the ratio to apply to the map or terrain alone, with the details added below.
3. Select the route name, date, distance, elapsed time, ascent, descent and elevation graph you want. You can edit the name and change units. Missing values are disabled. An ≈ marks an estimate. FIT elapsed time includes pauses when the file supplies a complete elapsed total.
4. Drag the **Trace** slider to adjust the route width from 0.5 to 12 points. Click the color swatch to change the line color. Your changes apply to the preview and the PNG for the current file.
5. Check the dimensions on **Save PNG**, then choose a destination. The image contains the selected details as visible text and graphics. The original route file stays unchanged. Choose **Preview** to return to the interactive chart.

### Piuma Was Unnecessary

For this ride through the Santa Monica Mountains, choose **Blackbird**, open **Frame & Save**, and select **4:5** and **View**. Choose a lime trace and include the distance, elapsed time, ascent, and elevation graph.

![The Frame & Save editor shows a lime route over the Blackbird map beside the 4:5 framing controls and Save PNG button.](https://imagedelivery.net/gaLGizR3kCgx5yRLtiRIOw/58380384-dd90-4748-9f71-5b3b131f3900/full)

Click **Save PNG**. With **View** selected, the map keeps its 4:5 frame. FIT Preview adds the ride statistics and elevation profile below it.

![The exported Piuma Was Unnecessary map shows the route above Malibu and Santa Monica, with ride statistics and a blue elevation profile.](https://imagedelivery.net/gaLGizR3kCgx5yRLtiRIOw/6986fb07-313a-42f3-ea25-6c9dc9163000/full)

### Install a rebuilt version

```sh
bash scripts/build-signed.sh Debug
bash scripts/install.sh --update
```

The installer stages and verifies the new app, saves the previous FIT Preview build under `.build/PreviousInstalls`, and unregisters competing copies from this project's build folders. It registers the installed app last so its file-type declarations survive cleanup, enables the extension, and resets Quick Look. Close and reopen Quick Look after updating.

Apple Maps uses MapKit snapshots with route overlays, drag-to-pan, scroll/pinch zoom, and zoom buttons. The sandboxed map helper renders the snapshots because Quick Look can deny access to [MapKit tile resources](https://developer.apple.com/forums/thread/766615). MapLibre uses the same helper to load its map resources and a fallback rendering clock for Quick Look views that WebKit treats as hidden.

## Data and privacy

![Data-flow diagram: the FIT recording, decoder, route segments, and summary remain on the Mac; Apple Maps supplies geographic imagery over the network.](docs/assets/fit-preview-data-flow.svg)

- **Local file decoding.** The source recording is opened read-only and is not uploaded.
- **Network basemap.** Apple Maps requests imagery from Apple. Optional MapLibre views request imagery from Mapbox, labels and buildings from OpenFreeMap, and terrain from Mapterhorn. Map-service requests can identify the geographic area being viewed.
- **Optional Mapbox account.** Apple Maps, Relief, basic Terrain and offline thumbnails need no token. The app and preview extension share the verified public token through the Mac’s Keychain. Native networking adds it to Mapbox requests. The map views never request your Mac’s current location.
- **Bounded file size.** Source recordings over 100 MB are rejected.

Activity time uses complete FIT session timer totals. When those are unavailable, complete session elapsed totals are labeled **Elapsed**. Large gaps between record timestamps are never interpreted as activity time. Missing summary fields remain absent; course files without sessions can use their recorded distance field.

### Metadata and elevation

The preview uses stored names from the displayed track or route, falling back to the document name and then the filename. It does not look up place names online. Start and finish coordinates appear in decimal degrees in selectable details. Measurement units follow the Mac's regional measurement settings.

FIT ascent and descent prefer complete session totals. When totals are unavailable, the preview estimates climbing and descending from point elevations only if every displayed GPS point has an elevation. The estimate uses a 3-meter vertical deadband within each segment and is labeled **Estimated**. Small changes accumulate against the last accepted elevation until they reach 3 meters. Estimated totals can differ from the recording device's totals.

The elevation profile uses geographic distance measured between adjacent GPS points, excluding gaps; this can differ from the file's supplied distance. Missing elevations and segment boundaries break the chart. Details identify partial elevation coverage. Minimum and maximum values calculated from available point elevations are labeled as sample values. Flat and below-sea-level profiles are supported.

FIT details include available speed, heart rate, cadence, power, sensor temperature, and energy summaries. File-supplied summaries take precedence. Fallback sensor summaries are explicitly labeled **Sample average**, **Sample maximum**, or **Sample minimum**; averages give equal weight to each available sample and may cover only part of the activity. Sensor temperature describes the device reading, not weather conditions. Files with multiple FIT sessions show sensor summaries per session rather than a combined average. Indoor files can show summaries without a GPS route.

GPX Garmin TrackPointExtension v1/v2 heart rate, cadence, and air temperature are supported. Other vendor sensor extensions are ignored. When distance and a valid duration are available without a supplied average speed, details calculate an average from those totals; **Elapsed average speed** includes pauses represented by that duration. Moving time and GPS-derived maximum speed are not inferred.

GPX 1.0 and 1.1 tracks and routes use the same map. When a file contains both, valid track points take precedence over the planned route. Each track segment and route remains separate; invalid coordinates split the line. Standalone waypoints are not connected into a route, so waypoint-only files show the no-route explanation.

GPX distance is estimated from adjacent coordinates within each segment and labeled **Approx.** It excludes elevation and the gaps between segments. **Elapsed** sums timestamp differences within segments only when all displayed points have valid, nondecreasing timestamps. Missing or reversed times leave duration absent. The date uses the first available displayed point timestamp, falling back to GPX metadata time. XML external resources are never fetched and custom internal entity declarations are rejected. The [GPX schema](https://www.topografix.com/GPX/1/1/) documents the source format.

## How it works

```mermaid
flowchart TD
    F["Finder: select .fit or .gpx + press space"] --> Q["Quick Look extension"]
    Q --> T{"File type"}
    T -->|FIT| D["Validate FIT + expand timestamps"]
    T -->|GPX| G["Parse GPX XML locally"]
    G --> R
    D --> S["Garmin FIT Swift SDK"]
    S --> R["Route segments + recorded summary"]
    R -->|summary| V["Native summary, details, and elevation"]
    R -->|route geometry| A["MapKit snapshot + native route drawing"]
    R -->|numeric route geometry| W["Bundled MapLibre + local route geometry"]
    M["Apple Maps imagery"] <--> A
    W <--> B["Native resource bridge"]
    B <--> X["Sandboxed FITMapResources.xpc"]
    X <--> P["Mapbox imagery / OpenFreeMap labels / Mapterhorn terrain"]
    classDef blue fill:#1263ff,color:#fff,stroke:#1263ff;
    classDef navy fill:#081b41,color:#fff,stroke:#081b41;
    classDef white fill:#fff,color:#081b41,stroke:#1263ff,stroke-width:2px;
    classDef green fill:#00895c,color:#fff,stroke:#00895c;
    class F,Q blue;
    class D,S,G white;
    class R green;
    class V,A,W,M,B,X,P navy;
```

| Module | Responsibility |
| --- | --- |
| [`Sources/Core`](Sources/Core) | FIT and GPX decoding, file-type routing, FIT timestamp expansion, summary model, route segments, and geographic bounds. |
| [`Sources/Preview`](Sources/Preview) | AppKit layout, stats formatting, MapKit snapshots, WebKit rendering, and the native resource bridge. |
| [`Sources/Extension`](Sources/Extension) | Asynchronous Quick Look requests, cancellation, and stale-preview protection. |
| [`Sources/App`](Sources/App) | Route windows, file opening and Quick Look setup. |
| [`Sources/Preview/Export`](Sources/Preview/Export) | Framing, optional details, elevation profile and PNG saving. |
| [`Sources/MapNetworking`](Sources/MapNetworking) | Shared XPC protocol, provider URL restrictions, resource limits, and peer-signing requirements. |
| [`Sources/MapService`](Sources/MapService) | Embedded sandboxed helper that fetches approved map resources over HTTPS. |
| [`WebMap`](WebMap) | MapLibre styles, worker setup, resource protocol, rendering clock, and sanitized diagnostics. |

Garmin's official FIT Swift SDK is pinned to **21.217.0**. That version rejects compressed timestamp headers, so a focused preprocessing module checks the file envelope, CRCs, and record boundaries, then expands compressed timestamps in memory. The implementation follows Garmin's FIT protocol specification. Review of OMATA Utility App's parser informed the timestamp and session handling.

The app imports and the extension supports `com.garmin.fit`, `com.omata.utility-app.fit`, and `com.topografix.gpx`. macOS can prefer OMATA's FIT identifier, which does not conform to Garmin's identifier. Both are declared explicitly. A native regression test compares the built extension's supported types with the system's preferred lowercase and uppercase FIT/GPX types.

## Tests and verification

```sh
# JavaScript styles, configuration, resource bridge, and diagnostics.
npm test

# Native decoding, metadata, layout, map worker, signing policy, and file types.
bash scripts/test.sh

# Optional: include a real recording in local decoding verification.
bash scripts/test.sh /path/to/recording.fit
```

The optional recording argument copies the file into ignored `.build/Verification`. The regular suites do not require live provider access. Activity recordings, local token configuration, and generated build resources are excluded from Git.

| November 1 verification | Result |
| --- | --- |
| Native suite | 69 tests passed, including decoding, metadata/elevation, layout, geometry, bundled-worker rendering, resource policy, signing requirements, and preferred file types. |
| JavaScript suite | 16 tests passed for styles, token handling, frame scheduling, resource decoding/cancellation, and diagnostic redaction. |
| Live offscreen Quick Look renderer | Apple snapshot completed; Blackbird and Satellite loaded satellite textures at Flat and 45°, with no source failures. |
| Installed Finder preview | User confirmed working after the build 2 file-type and registration correction. |

To repeat the live renderer check with authorized provider access and a verified token in Keychain, run the signed fixture.

```sh
bash scripts/verify-quicklook.sh --live-providers
```

This finite fixture uses a fixed Central Park route and a separate test-only document type. It checks loaded raster textures, runs offscreen without desktop input, and removes its test registration afterward. Add `--reuse-build` to reuse an existing signed fixture. These renderer checks and the preferred-type regression cover separate parts of the preview path. The [verification notes](docs/VERIFICATION.md) retain the history and [remaining manual checks](docs/VERIFICATION.md#remaining-visual-acceptance).

## Troubleshooting

### Generic file icon instead of the route overview

1. Install a build containing the November 1 fixes. The older prerelease advertises Garmin FIT and GPX types; the current source also supports OMATA's FIT type.
2. Rebuild and run `bash scripts/install.sh --update` from the same checkout. The final app registration must follow removal of stale build copies.
3. Choose **FIT Preview → Quick Look Settings…**. If you see a list of extensions, click the info button next to **Quick Look**. Turn on **FIT Route Preview** for the Space bar and **FIT Route Thumbnails** for file icons. You can also reach Quick Look through **System Settings → General → Login Items & Extensions**.
4. Close and reopen Quick Look.

Inspect the active registration and the file's cached metadata:

```sh
pluginkit -m -v -i com.nearfuturelaboratory.fitpreview.quicklook
mdls -name kMDItemContentType /path/to/recording.fit
```

The active registration should point to the installed app, normally `~/Applications/FIT Preview.app`. Spotlight can retain older metadata; the native preferred-type test uses live macOS type resolution. The `PreviewLifecycle` log category records preparation and decoding failures without filenames or coordinates.

### Route and statistics appear, but imagery is blank

In Quick Look, the basemaps use the embedded `FITMapResources.xpc` helper. Install the complete app bundle, including that helper. If Blackbird or Satellite is disabled, check **FIT Preview → Settings…**. A numeric status of zero in diagnostics means no HTTP response. HTTP 401 or 403 means the provider rejected the request. See [map configuration and diagnostics](docs/MAPLIBRE.md#loading-diagnostics).

```sh
log show --last 10m --style compact --predicate 'subsystem == "com.nearfuturelaboratory.fitpreview" AND (category == "PreviewLifecycle" OR category == "MapImagery" OR category == "MapResources")'
```

Imagery failures leave locally decoded statistics available. Use **Fit Route** to retry an Apple Maps snapshot, or select another configured basemap.

## Release preparation

The signed Debug and Release builds use Developer ID profiles for shared Keychain access. The app, both extensions and the map helper are sandboxed. No build copies the local token into the bundle. The [distribution guide](docs/DISTRIBUTION.md) describes immutable source snapshots, Node dependency preparation, all four signed components, packaging, and checksums.

For 1.2 Release 2, all four components passed Developer ID and hardened runtime checks. The public DMG and the app inside passed ticket validation and Gatekeeper assessment. Clean installation and Finder behavior on a second Mac remain unverified.


## Project configuration and dependencies

[`project.yml`](project.yml) is the XcodeGen source. XcodeGen is needed only when changing target configuration:

```sh
xcodegen generate
```

Keep the generated project, property lists, entitlements, and package lockfile together. The runtime dependency is Garmin's official FIT Swift SDK, which depends on Apple Swift Collections. See [third-party notices](THIRD_PARTY_NOTICES.md) for their license links.
