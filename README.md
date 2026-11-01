# FIT Preview

**Select a FIT or GPX file in Finder. Press the space bar. Explore the route on a geographic map.**

### FIT file preview

![Actual Quick Look preview of a FIT file showing its recorded coastal route, distance, activity time, and map controls.](https://imagedelivery.net/gaLGizR3kCgx5yRLtiRIOw/34222f95-f3fe-4b92-ed59-55e13e863b00/full)

### GPX file preview

![Actual Quick Look preview of a GPX file showing its route along Malibu and into the Santa Monica Mountains, approximate distance, elapsed time, and map controls.](https://imagedelivery.net/gaLGizR3kCgx5yRLtiRIOw/badd1de5-42eb-4855-5a87-d3c465d34f00/full)

<p align="center">
  <img alt="Platform: macOS 15 or later" src="https://img.shields.io/badge/macOS-15%2B-1263ff?style=flat-square" />
  <img alt="Native AppKit and MapKit interface" src="https://img.shields.io/badge/native-AppKit%20%2B%20MapKit-081b41?style=flat-square" />
  <img alt="FIT and GPX decoded locally" src="https://img.shields.io/badge/FIT%20%2B%20GPX-decoded%20locally-00895c?style=flat-square" />
  <img alt="Release status: development build" src="https://img.shields.io/badge/status-development%20build-ff675c?style=flat-square" />
</p>

FIT Preview is a native macOS app with an embedded Quick Look extension for FIT activity and course files and GPX tracks and routes. It reads the recording on your Mac and draws its route over a labeled Apple Maps basemap by default. Development builds also offer optional Blackbird and Satellite views using bundled MapLibre GL JS; see the [MapLibre setup and acceptance checks](docs/MAPLIBRE.md).

The screenshots above show the installed Quick Look extension previewing a real FIT file and a real GPX file. The example filenames preserve the privacy of the source filenames. The data-flow diagram below explains local decoding and map imagery. See the [verification notes](docs/VERIFICATION.md).

## What appears in the preview

| Feature | Behavior |
| --- | --- |
| **Geographic route overview** | Frames the complete recorded route with margin, including routes crossing the international date line. |
| **Interactive map** | Pan, zoom, and use **Fit Route** to return to the overview. |
| **Start and finish** | Markers identify the first and last valid GPS positions. |
| **Recorded summary** | Shows available date, distance, and time. GPX distance is approximate and GPX duration is labeled Elapsed. |
| **Route metadata** | Shows stored route names, ascent/descent, elevation range, activity type, and source/device information when available. |
| **Elevation profile** | A static chart below the map shows elevation against geographic distance, preserving segment breaks and missing elevations. |
| **Expandable details** | Select **Show details** for copyable start/finish coordinates, stored descriptions, sensor summaries, and session details. |
| **GPS gaps and pauses** | Missing positions, FIT timer stops and session boundaries, and GPX track segments remain separate. |
| **Files without GPS** | Displays an explanation and any available summary, including indoor activities and settings files. |
| **Invalid files** | Displays a readable error for unreadable, malformed, or oversized recordings. |

## Get started

[**Download FIT Preview for macOS**](https://github.com/bleeckerj/nfl-fit-file-preview/releases/tag/v1.0.0-preview.2)

The development prerelease supports FIT and GPX files on macOS 15 or later, with Apple silicon and Intel executables. It is Developer ID-signed and **not notarized**. Independent installation on another Mac and runtime behavior on Intel and macOS 15 remain unverified. See the [release notes and checksums](https://github.com/bleeckerj/nfl-fit-file-preview/releases/tag/v1.0.0-preview.2).

1. Open the DMG and drag **FIT Preview.app** into **Applications**.
2. Open the app once and keep it installed; it contains the Quick Look extension.
3. Select a `.fit` or `.gpx` file in Finder and press **space**.

macOS may block the first launch of this unnotarized preview. Follow [Apple's instructions for downloaded apps](https://support.apple.com/guide/mac-help/mh40616/mac).

### Build requirements

- macOS 15 or later.
- Xcode with Swift 6 package support; development was verified with Xcode 27 on macOS 27.0.1.
- Node.js 22 or later and `npm ci` for the bundled MapLibre resources.
- Network access for initial dependency downloads and map imagery.

```sh
git clone https://github.com/bleeckerj/nfl-fit-file-preview.git
cd nfl-fit-file-preview
npm ci
bash scripts/build.sh
bash scripts/install.sh
```

You can also open [FITPreview.xcodeproj](FITPreview.xcodeproj) in Xcode and build the **FITPreview** scheme. Garmin's FIT SDK version and the resolved dependencies are pinned in the project and package lockfile.

### Preview a recording

1. Keep **FIT Preview.app** in `/Applications` or `~/Applications`; it contains the extension Finder uses.
2. Select a `.fit`, `.FIT`, `.gpx`, or `.GPX` file in Finder.
3. Press **space** to open Quick Look.
4. Explore the map, then press **space** again to close the preview.

If Finder shows a generic file icon, enable **FIT Route Preview** in **System Settings → General → Login Items & Extensions → Quick Look**, then close and reopen the preview.

### Install a rebuilt version

```sh
bash scripts/build.sh
bash scripts/install.sh --update
```

The installer stages and verifies the new app, saves the previous FIT Preview build under `.build/PreviousInstalls`, unregisters competing copies from this project's build folders, and registers the updated extension. Close and reopen Quick Look after updating.

Apple Maps uses MapKit snapshots with route overlays, drag-to-pan, scroll/pinch zoom, and zoom buttons. This avoids a [macOS Quick Look issue with missing MapKit tiles](https://developer.apple.com/forums/thread/766615). MapLibre includes a fallback rendering clock for Quick Look views that WebKit treats as hidden and a sandboxed map-resource helper for Quick Look hosts that restrict direct networking.

## Data and privacy

![Data-flow diagram: the FIT recording, decoder, route segments, and summary remain on the Mac; Apple Maps supplies geographic imagery over the network.](docs/assets/fit-preview-data-flow.svg)

- **Local file decoding.** The source recording is opened read-only and is not uploaded.
- **Network basemap.** Apple Maps requests imagery from Apple. Optional MapLibre views request imagery from Mapbox, labels and buildings from OpenFreeMap, and terrain from Mapterhorn. Map-service requests can identify the geographic area being viewed.
- **No account or backend.** Apple Maps requires no login or API key. Blackbird and Satellite require a public Mapbox token configured at build time. Neither renderer requests the Mac's current location.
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
flowchart LR
    F["Finder: select .fit or .gpx + press space"] --> Q["Quick Look extension"]
    Q --> T{"File type"}
    T -->|FIT| D["Validate FIT + expand timestamps"]
    T -->|GPX| G["Parse GPX XML locally"]
    G --> R
    D --> S["Garmin FIT Swift SDK"]
    S --> R["Route segments + recorded summary"]
    R --> V["AppKit preview + MapKit map"]
    M["Apple Maps imagery"] --> V
    classDef blue fill:#1263ff,color:#fff,stroke:#1263ff;
    classDef navy fill:#081b41,color:#fff,stroke:#081b41;
    classDef white fill:#fff,color:#081b41,stroke:#1263ff,stroke-width:2px;
    classDef green fill:#00895c,color:#fff,stroke:#00895c;
    class F,Q blue;
    class D,S,G white;
    class R green;
    class V,M navy;
```

| Module | Responsibility |
| --- | --- |
| [`Sources/Core`](Sources/Core) | FIT and GPX decoding, file-type routing, FIT timestamp expansion, summary model, route segments, and geographic bounds. |
| [`Sources/Preview`](Sources/Preview) | AppKit layout, stats formatting, MapKit route geometry, and map rendering. |
| [`Sources/Extension`](Sources/Extension) | Asynchronous Quick Look requests, cancellation, and stale-preview protection. |
| [`Sources/App`](Sources/App) | Host app and setup guidance. |

Garmin's official FIT Swift SDK is pinned to **21.217.0**. That version rejects compressed timestamp headers, so a focused preprocessing module checks the file envelope, CRCs, and record boundaries, then expands compressed timestamps in memory. The implementation follows Garmin's FIT protocol specification. Review of OMATA Utility App's parser informed the timestamp and session handling.

The imported file types are `com.garmin.fit` and `com.topografix.gpx`. Files associated with another application's unrelated identifier may require a matching supported-type declaration.

## Tests and verification

```sh
# Run the automated suite.
bash scripts/test.sh

# Include a real recording in local integration verification.
bash scripts/test.sh /path/to/recording.fit
```

The second command copies the recording to the ignored `.build/Verification` folder. Activity recordings and build artifacts are excluded from Git.

**Metadata verification, October 28, 2026: 55 full-suite tests passed, followed by two targeted native UI tests.** Coverage includes supplied versus estimated elevation totals, sensor summaries, multiple FIT sessions, GPX extension namespaces and CDATA, regional units, 25,000 elevation-bearing points, details scrolling and reset behavior, and chart drawing in light and dark appearances. The app and extension built successfully. The updated native preview has not been visually checked in Finder; see the [verification notes](docs/VERIFICATION.md).

**GPX verification, October 25, 2026: 38 tests passed, including 15 GPX tests.** GPX coverage includes tracks and routes, namespaces, segment boundaries, estimated distance, elapsed time, external entity isolation, invalid XML, file dispatch, cancellation, size limits, and 25,000 points.

**Original FIT verification: 23 tests passed.** Coverage includes binary decoding, compressed timestamp rollover, big-endian records, developer payload preservation, CRC failures, malformed definitions, missing GPS, valid zero coordinates, multiple sessions, pause gaps, cancellation, date-line geometry, and a 25,000-point recording. A real OMATA recording with **6,491 GPS points** decoded in approximately **one second** on the development Mac.

The original app build, strict signature checks, FIT type resolution, extension registration, and extension process launch were verified. Visible map imagery, framing, markers, pan/zoom, resizing, file switching, and offline presentation remain on the [visual acceptance checklist](docs/VERIFICATION.md#remaining-visual-acceptance).

For registration diagnostics:

```sh
pluginkit -m -v -i com.nearfuturelaboratory.fitpreview.quicklook
mdls -name kMDItemContentType /path/to/recording.fit
```

Spotlight metadata may retain a dynamic type from before installation; Launch Services can resolve the current FIT type independently.

## Release preparation

The local Debug build uses an ad hoc signature. The downloadable universal prerelease uses Developer ID signing. Both app and extension are sandboxed. The [distribution guide](docs/DISTRIBUTION.md) describes immutable source snapshots, packaging, signatures, and checksums.

A notarized release still needs:

- Hardened runtime, notarization, and a stapled approval ticket.
- Clean-install and Finder checks on another Mac, including supported macOS versions and any advertised CPU architectures.

The app supports FIT and GPX route previews with optional metadata and a static elevation chart. Playback and Finder thumbnails are outside the current implementation.

## Project configuration and dependencies

[`project.yml`](project.yml) is the XcodeGen source. XcodeGen is needed only when changing target configuration:

```sh
xcodegen generate
```

Keep the generated project, property lists, entitlements, and package lockfile together. The runtime dependency is Garmin's official FIT Swift SDK, which depends on Apple Swift Collections. See [third-party notices](THIRD_PARTY_NOTICES.md) for their license links.
