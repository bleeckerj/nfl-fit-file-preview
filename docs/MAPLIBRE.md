# Maps: setup, networking, and verification

Choose Apple Maps or Relief in the Quick Look header. Relief works in Release builds using OpenFreeMap and Mapterhorn. Use Tilt, the rotation buttons, or Place Names to adjust the map. Click a sample in the chart to enable Orbit Point. Fit Route restores the full route with a flat, north-up view.

For files with a route line, select Terrain to see the ground around it. Relief uses elevation tints, contour lines, and low-angle shading. Blackbird and Satellite drape monochrome or color imagery over the same model when a public Mapbox token is configured. Terrain opens with Relief or the selected satellite basemap.

Drag to rotate or tilt. Hold Shift and drag, or drag with the right mouse button, to slide the model without changing the viewing angle or zoom. Scroll or pinch to zoom. Height starts at 1.5× and adjusts from 1× to 3×. The chart marker follows the terrain surface, and Reset View fits the whole route.

Use **Background** to switch between **Clouds** (slowly drifting pixel clouds), **Stars** (a twinkling night sky), and **Void** (solid near-black). Terrain starts with Clouds and remembers your choice across previews. Changing the background keeps the current camera position, height, surface, and chart marker. Reset View keeps your background. Turn on Reduce Motion in macOS to hold the clouds and stars still.

| Basemap | Rendering | Configuration |
| --- | --- | --- |
| Apple Maps | Native MapKit snapshot with locally drawn route and markers; drag, scroll/pinch, zoom buttons, and Fit Route. | No token. Flat overview. |
| Relief | OpenFreeMap vectors, geographic labels, and Mapterhorn hillshade and terrain. | Public providers. |
| Blackbird | Monochrome satellite imagery, white labels, building volumes, and a lime route. | Debug public Mapbox token. |
| Satellite | Color satellite imagery, geographic labels, and a yellow route. | Debug public Mapbox token. |

The November 1 development build loaded Apple snapshots and satellite textures for both MapLibre styles at both tilts in a genuine offscreen Quick Look host. The installed build 2 preview was subsequently confirmed working after its FIT type registrations were corrected. See [the current verification status](VERIFICATION.md#current-status--november-1-2026) for evidence and remaining manual coverage.

Blackbird uses Overland Traces' monochrome Mapbox satellite recipe: saturation −1, contrast 0.15, white Noto Sans labels, gray building extrusions, terrain at 1×, and an acid-lime route. Satellite uses its Terra color imagery and geographic label recipe, terrain at 1.15×, and a yellow route with a dark outline. Building coverage depends on OpenFreeMap and becomes visible at zoom 14 and above. This version shows a static route overview. It does not implement Blackbird's moving Camera Platform, altitude, lens, or playback controls.

## Local configuration and build

Use Node.js 22 or later and run `npm ci` once in the project folder. MapLibre GL JS 6.10.0 and the resource bundler are pinned in the package lockfile. Xcode and `bash scripts/build.sh` run the same resource build phase. Garmin's native dependencies still use Swift Package Manager.

For Debug development builds, create the ignored file `Configuration/MapLibre.local.json` with a `publicToken` field containing your dedicated public Mapbox token. Use your own `pk.` token with read permissions for satellite imagery. Secret `sk.` tokens are rejected. Do not commit the local configuration or generated resources. Rebuild after changing configuration; Xcode copies the inspectable public token into the extension bundle, and Mapbox requests include it.

```json
{
  "publicToken": "pk.YOUR_PUBLIC_TOKEN"
}
```

Replace the placeholder with the dedicated public token, then build and update the installation:

```sh
npm ci
bash scripts/build.sh
bash scripts/install.sh --update
```

Close and reopen Quick Look after installing. Debug reads the local token configuration. Release and other non-Debug builds omit it automatically. The local installer checks for a bundled token when the checkout or installed app has Mapbox configured. Public MapLibre-enabled releases require end-user token setup.

Apple Maps, Relief, and Terrain are available without local token configuration. Invalid token configuration fails the build with a message that excludes the supplied value.

The web document uses `https://fit-preview.invalid/` as its local base URL; it is generated and loaded from the bundle, without fetching that address. Provider requests are made by the native helper without a website referrer. Website-restricted tokens may reject these requests. Check the dedicated development token's account access and restrictions; do not widen a production website token automatically. Source recordings are never sent to Mapbox.

## Packaging and privacy

MapLibre JavaScript, CSS, worker code, and the unmodified Mapbox logo are bundled at build time. Runtime use needs no CDN or local server. Node is a build dependency, not an installed-app dependency. The web view uses nonpersistent website storage. Quick Look can display a remote view that WebKit still treats as hidden, pausing its native animation frames. Each requested frame has a 50 ms timer fallback; the first callback cancels the other, and no timer runs while the map is idle. The native worker test exercises this production behavior without injecting a test clock. Map objects, workers, handlers, and timers are discarded when switching to Apple Maps or clearing a file.

File decoding and the chart run on the Mac. The bundled web view receives route coordinates, placemark names, and the chart cursor for display. Provider requests use tile addresses for the viewed area. If Terrain is unavailable, return to Map for the route and chart.

Mapbox's logo and TileJSON imagery credits, OpenFreeMap's TileJSON attribution, and Mapterhorn attribution remain visible. Provider links open only when clicked. The extension retains its existing network-client entitlement and sandbox settings.

## Quick Look resource path

Quick Look can deny outbound networking even with the extension's network-client entitlement. MapLibre loads provider resources through `FITMapResources.xpc`, embedded at `FITQuickLook.appex/Contents/XPCServices/FITMapResources.xpc`. This sandboxed helper has its own network-client entitlement. MapLibre's custom resource protocol sends requests to the native WebKit bridge, which calls the helper and returns response bytes for local decoding.

| Host | Resource loading |
| --- | --- |
| Installed Quick Look extension | Native WebKit bridge and embedded XPC helper. |
| Standalone browser or unit-test bundle without the helper | Ordinary HTTPS requests through MapLibre. |

The extension pins the helper's code-signing hash. The helper requires the same user and the expected extension identifier through [Foundation's peer requirement API](https://developer.apple.com/documentation/foundation/nsxpcconnection/setcodesigningrequirement(_:)); certificate-signed builds also require the same Apple signing team. Local ad hoc builds have no signing team.

HTTPS GET requests are restricted to the configured Mapbox satellite, OpenFreeMap label/font, and Mapterhorn terrain endpoints. Redirects use the same restrictions. Each resource is limited to 12 MiB, with up to 128 requests per connection, a 20-second request timeout, and a 30-second resource timeout. Replaced maps cancel outstanding requests. The helper never receives the FIT/GPX file, filename, statistics, or full route geometry. No sandbox exceptions or local HTTP service are required.

## Acceptance checks

Run `npm test`, `bash scripts/test.sh`, and `bash scripts/build.sh`. On November 1, 16 JavaScript and 69 native tests passed. Native coverage includes bundled-worker startup, route serialization, date-line geometry, empty routes, 25,000 points, provider URL policy, peer-signing requirements, and preferred FIT/GPX identifiers. JavaScript coverage includes style validation, Debug/Release token handling, the hidden-view clock, resource decoding/cancellation, and diagnostic redaction.

For an authorized live-provider check in a genuine Quick Look host:

```sh
bash scripts/verify-quicklook.sh --live-providers
```

The isolated fixture checks Apple snapshot completion and actual satellite textures for Blackbird and Satellite at both tilts, using a fixed Central Park route. It runs for 60 seconds offscreen without desktop input and removes its test-only registration afterward. Generated apps, projects, and results stay under ignored `.build/QuickLookVerification`. Add `--reuse-build` to check an already-built signed fixture. The fixture uses a custom `fitmapcheck` document type and synthetic geometry; the separate native type regression checks real FIT/GPX type selection. A browser rendering check alone does not establish Quick Look behavior.

After an explicitly authorized installation, inspect genuine FIT and GPX files in Finder. Verify each style at Flat and 45°, full-route framing, start/finish markers, segment gaps, labels, buildings at close zoom, readable attribution, pan/zoom/rotation, Fit Route, keyboard controls, resizing, rapid file switches, offline status, and recovery. Test both small and large previews. Keep missing-token, rejected-token, and WebKit process-termination checks separate from successful imagery loading.

The user's build 2 confirmation establishes that the installed preview is working. The full interaction checklist above, independent installations, and platform compatibility checks require their own evidence. Installation, signed distribution, and publication are separate actions.

## Loading diagnostics

The rendered status requires a nonempty viewport and at least one loaded satellite texture when a provider token is configured. A loaded style or label layer alone does not establish imagery availability. Provider failures retain their source, HTTP status when available, and hostname. Content Security Policy failures retain the blocked directive and hostname. Request paths, query strings, tokens, error-message text, and route coordinates are excluded from these diagnostics.

| Symptom | Check |
| --- | --- |
| Generic file icon with no custom overview | Check the installed type declarations and registration using [README troubleshooting](../README.md#generic-file-icon-instead-of-the-route-overview). |
| Blackbird/Satellite choices disabled | Configure a Debug public token and rebuild; Release intentionally omits local token configuration. |
| Route or labels appear over a blank basemap | Confirm the complete current app and embedded helper are installed; inspect `MapImagery` and `MapResources` events. |
| Status zero or a connection failure | No HTTP response was received. Check provider connectivity and the current helper installation. |
| HTTP 401/403 | Verify the dedicated public token and provider account restrictions. |
| Apple Maps snapshot unavailable | Check connectivity and use Fit Route to retry. Local statistics remain available. |

The native extension logs up to three imagery failure snapshots per displayed route under subsystem `com.nearfuturelaboratory.fitpreview`, category `MapImagery`. `MapResources` logs helper-connection or signing failures. `PreviewLifecycle` logs request preparation and decode failures. Inspect these in Console or filter them together:

```sh
log show --last 10m --style compact --predicate 'subsystem == "com.nearfuturelaboratory.fitpreview" AND (category == "PreviewLifecycle" OR category == "MapImagery" OR category == "MapResources")'
```

A fresh Quick Look preview must be opened after installing updated code. Logs omit filenames, route coordinates, request paths, query strings, token values, and provider error-message text. Encoded custom-protocol URLs are excluded from hostname diagnostics.
