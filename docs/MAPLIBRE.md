# Blackbird and Satellite development preview

The Quick Look header offers Apple Maps, Blackbird, and Satellite. Apple Maps is the initial default and requires no token. Blackbird and Satellite require local build configuration. Select Flat or 45° for MapLibre, pan and zoom, or rotate with the map navigation control. Fit Route restores a north-up overview at the selected tilt. A new file retains the current style and tilt and fits its complete route.

Blackbird uses Overland Traces' monochrome Mapbox satellite recipe: saturation −1, contrast 0.15, white Noto Sans labels, gray building extrusions, terrain at 1×, and an acid-lime route. Satellite uses its Terra color imagery and geographic label recipe, terrain at 1.15×, and a yellow route with a dark outline. Building coverage depends on OpenFreeMap and becomes visible at zoom 14 and above. This version shows a static route overview. It does not implement Blackbird's moving Camera Platform, altitude, lens, or playback controls.

## Local configuration and build

Use Node.js 22 or later and run `npm ci` once in the project folder. MapLibre GL JS 6.10.0 and the resource bundler are pinned in the package lockfile. Xcode and `bash scripts/build.sh` run the same resource build phase. Garmin's native dependencies still use Swift Package Manager.

For Debug development builds, create the ignored file `Configuration/MapLibre.local.json` with a `publicToken` field containing your dedicated public Mapbox token. Use your own `pk.` token with read permissions for satellite imagery. Secret `sk.` tokens are rejected. Do not commit the local configuration or generated resources. Rebuild after changing configuration; Xcode copies the inspectable public token into the extension bundle, and Mapbox requests include it.

Julian authorized reuse of the OVERLAND TRACES public token for personal development. It is stored only in the ignored local configuration. Release and other non-Debug builds omit that configuration automatically. Public releases must use end users' own tokens; a user-facing token setup interface remains future work before distributing MapLibre-enabled builds.

Without this file, the build succeeds with Apple Maps and disabled MapLibre choices. A visible setup hint explains the requirement. Invalid configuration fails the build with a message that excludes the supplied value.

The web document uses `https://fit-preview.invalid/` as its local base URL; it is generated and loaded from the bundle, without fetching that address. Requests omit the referrer. A token restricted to website URLs may reject these native requests. Check account/API access and token restrictions against the native view; do not widen the production website token automatically. Source recordings are never sent to Mapbox.

## Packaging and privacy

MapLibre JavaScript, CSS, worker code, and the unmodified Mapbox logo are bundled at build time. Runtime use needs no CDN or local server. Node is a build dependency, not an installed-app dependency. The web view uses nonpersistent website storage. Quick Look can display a remote view that WebKit still treats as hidden, pausing its native animation frames. Each requested frame has a 50 ms timer fallback; the first callback cancels the other, and no timer runs while the map is idle. The native worker test exercises this production behavior without injecting a test clock. Map objects, workers, handlers, and timers are discarded when switching to Apple Maps or clearing a file.

FIT/GPX decoding, statistics, metadata, and elevation remain native and local. Only numeric route geometry enters the embedded web view. Map requests disclose the viewed geographic area to Mapbox, OpenFreeMap, and Mapterhorn. Network failures leave native statistics available and show an instruction to select Apple Maps. The preview never silently switches providers.

Mapbox's logo and TileJSON imagery credits, OpenFreeMap's TileJSON attribution, and Mapterhorn attribution remain visible. Provider links open only when clicked. The extension retains its existing network-client entitlement and sandbox settings.

## Acceptance checks

Run `npm test`, `bash scripts/test.sh`, and `bash scripts/build.sh`. Native tests include bundled-worker startup, route serialization, date-line geometry, empty routes, and 25,000 points. Browser rendering is supplementary evidence; it does not establish Finder-hosted behavior.

After an explicitly authorized installation, inspect genuine FIT and GPX files in Finder. Verify each style at Flat and 45°, full-route framing, start/finish markers, segment gaps, labels, buildings at close zoom, readable attribution, pan/zoom/rotation, Fit Route, keyboard controls, resizing, rapid file switches, offline status, and recovery. Test both small and large previews. Keep missing-token, rejected-token, and WebKit process-termination checks separate from successful imagery loading.

Do not describe this integration as visually accepted until those Finder checks and live provider checks pass. Installation, signed distribution, and publication are separate actions.
