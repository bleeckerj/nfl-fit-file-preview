# Maps: setup, networking, and verification

Choose Apple Maps or Relief in the Quick Look header. Relief works in Release builds using OpenFreeMap and Mapterhorn.

On every map, drag to pan and scroll to zoom. Hold Control or Option and scroll to rotate around the center of the view. The arrows turn the map 15° at a time. These controls work in Preview and Frame & Save.

Hold ⌘ and drag up to increase tilt or down to flatten the view. The Tilt slider follows the gesture from 0° to 60°. Apple Maps refreshes the image as MapKit supplies each view.

Use **Height** beside **Tilt** to scale elevation from 1× to 3× in steps of 0.1×. Relief and Blackbird start at 1× and Satellite starts at 1.15×. Once you adjust Height, the three maps share your setting for that route. Terrain has its own setting. Apple Maps supports camera tilt and rotation with a fixed elevation scale. Its Height slider stays disabled.

In Relief, Blackbird, and Satellite, use **Place Names** to show or hide labels. To keep a specific location centered, click a point on the interactive chart in Preview. **Orbit Point** appears when the point has GPS coordinates. Turn it on to rotate and tilt by dragging. ⌘-drag still changes only the tilt. Turn off Orbit Point to pan again. Fit Route restores the full route with a flat, north-up view.

For files with a route line, select Terrain to see the ground around it. Relief uses elevation tints, contour lines, and low-angle shading. Blackbird and Satellite drape monochrome or color imagery over the same model when a public Mapbox token is configured. Terrain opens with Relief or the selected satellite basemap.

Drag to rotate or tilt. Control-scroll or Option-scroll to rotate around the center. Hold Shift and drag, or drag with the right mouse button, to slide the model without changing the viewing angle or zoom. Scroll or pinch to zoom. Height starts at 1.5× and adjusts from 1× to 3×. The chart marker follows the terrain surface, and Reset View fits the whole route.

**Place Names** starts on. Terrain shows nearby towns, neighborhoods, peaks, and bodies of water where OpenFreeMap has labels. The text stays upright as you rotate the model. Map and Terrain share the setting, and saved PNGs follow it.

Use **Background** to switch between **Clouds** (slowly drifting pixel clouds), **Stars** (a twinkling night sky), and **Void** (solid near-black). Terrain starts with Clouds and remembers your choice across previews. Changing the background keeps the current camera position, height, surface, and chart marker. Reset View keeps your background. Turn on Reduce Motion in macOS to hold the clouds and stars still.

| Basemap | Rendering | Configuration |
| --- | --- | --- |
| Apple Maps | MapKit snapshots with tilt, rotation, pan, and zoom. FIT Preview draws the route and markers locally. | No token. |
| Relief | OpenFreeMap vectors, geographic labels, and Mapterhorn hillshade and terrain. | Public providers. |
| Blackbird | Monochrome satellite imagery, white labels, building volumes, and a lime route. | Verified public Mapbox token. |
| Satellite | Color satellite imagery, geographic labels, and a yellow route. | Verified public Mapbox token. |

The November 1 development build loaded Apple snapshots and satellite textures for both MapLibre styles at both tilts in a genuine offscreen Quick Look host. The installed build 2 preview was subsequently confirmed working after its FIT type registrations were corrected. See [the current verification status](VERIFICATION.md#current-status--november-1-2026) for evidence and remaining manual coverage.

Blackbird uses Overland Traces' monochrome Mapbox satellite recipe: saturation −1, contrast 0.15, white Noto Sans labels, gray building extrusions, terrain at 1×, and an acid-lime route. Satellite uses its Terra color imagery and geographic label recipe, terrain at 1.15×, and a yellow route with a dark outline. Building coverage depends on OpenFreeMap and becomes visible at zoom 14 and above. This version shows a static route overview. It does not implement Blackbird's moving Camera Platform, altitude, lens, or playback controls.

## Local configuration and build

Use Node.js 22 or later and run `npm ci` once in the project folder. MapLibre GL JS 6.10.0 and the resource bundler are pinned in the package lockfile. Xcode and `bash scripts/build.sh` run the same resource build phase. Garmin's native dependencies still use Swift Package Manager.

Open **FIT Preview → Settings…** (⌘,) in the installed application. The Map and Terrain menus also have a **Mapbox Settings…** action. If Quick Look cannot open the app, open it from Applications. Choose [**Sign up for free**](https://account.mapbox.com/auth/signup/) for a personal Mapbox key or [**Access tokens**](https://console.mapbox.com/account/access-tokens/) for an existing account. **How do I get a token?** explains how to copy a public token starting with `pk.` and how free usage limits work. Enter it in the masked field, choose **Test Connection**, then **Save**. The native downloader tests a single fixed satellite tile. It rejects secret tokens locally.

The app and preview extension share a device-local Keychain item. Shared preferences hold verification status, a random identifier and the last successful test time. To switch accounts, test a new token and choose **Replace**. A failed replacement keeps the saved token. **Remove** deletes the local item. Offline and temporary service errors keep the previous verification time. An authentication failure disables imagery until verification succeeds.

Build the installable app with `bash scripts/build-signed.sh Debug` and run `bash scripts/install.sh --update` to replace an existing installation. The ad hoc Xcode build supports the token-free maps. For one-time migration of an existing ignored `Configuration/MapLibre.local.json` file with a `publicToken` field, run this command from the repository root after a signed Debug build.

```sh
".build/Signed/Debug/current/FIT Preview.app/Contents/MacOS/FIT Preview" --import-development-mapbox < Configuration/MapLibre.local.json
```

The importer verifies the tile and skips an existing credential. It is absent from Release. The installer never imports automatically. Keep local configuration files and old Debug backups private. Earlier builds embedded tokens in their resources.

Native Swift adds authorization only to approved satellite requests. WebKit receives availability and sanitized tile templates. The generated web document uses `https://fit-preview.invalid/` as its local base URL. The native downloader sends no website referrer. Website-restricted tokens may reject these requests. Check the dedicated token’s account access and restrictions. Source recordings stay on the Mac.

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

HTTPS GET requests are restricted to the configured Mapbox satellite, OpenFreeMap label/font, and Mapterhorn terrain endpoints. Redirects use the same restrictions. Each resource is limited to 12 MiB, with up to 128 requests per connection, a 20-second request timeout, and a 30-second resource timeout. Replaced maps cancel outstanding requests.

Map requests omit the source file, filename, statistics, and route geometry. Clicking **Open with FIT Preview** sends a temporary file bookmark to the local helper on a separate connection. The helper asks macOS to open the original file in FIT Preview without storing the bookmark or uploading the file.

## Acceptance checks

Run the camera comparison with a network connection. It checks route positions against MapKit at two scales and five camera settings over Central Park.

```sh
xcrun swiftc Sources/MapNetworking/AppleMapSnapshot.swift Sources/MapNetworking/AppleMapProjection.swift Verification/AppleCamera.swift -o .build/apple-camera-check
.build/apple-camera-check
```

Run `npm test`, `bash scripts/test.sh`, and `bash scripts/build.sh`. On November 1, 16 JavaScript and 69 native tests passed. Native coverage includes bundled-worker startup, route serialization, date-line geometry, empty routes, 25,000 points, provider URL policy, peer-signing requirements, and preferred FIT/GPX identifiers. JavaScript coverage includes style validation, credential-free style URLs, the hidden-view clock, resource decoding/cancellation, and diagnostic redaction.

The FITPreview scheme unregisters its temporary app after building. Check that Finder still uses the installed copy after `bash scripts/test.sh` with `pluginkit -m -A -D -v -i com.nearfuturelaboratory.fitpreview.quicklook`. When FIT Preview is installed, the result should list its extension in Applications and no copies under `.build`.

After `bash scripts/build-signed.sh Debug`, run the following check to save, reopen, replace, and delete a temporary Keychain item. It uses a random account and leaves the saved Mapbox token untouched.

```sh
".build/Signed/Debug/current/FIT Preview.app/Contents/MacOS/FIT Preview" --check-mapbox-keychain
```

For a live check, save a working token in Settings and run the signed fixture. Use `--public` for the ad hoc fixture without Mapbox.

```sh
bash scripts/verify-quicklook.sh --live-providers
```

The signed fixture uses the shared Keychain and preferences. It checks the Settings handoff or the directions in both menus, Apple Maps, Blackbird and Satellite at two tilts, Terrain and PNG export. It uses a synthetic Central Park route and a separate `fitmapcheck` document type. Xcode manages the verification extension’s Developer ID profile.

The script temporarily installs the verification host in a unique folder in `~/Applications`, refreshes Quick Look and runs the preview offscreen for 60 seconds. It unregisters the fixture and moves the copy back to the ignored `.build/QuickLookVerification` folder afterward. Add `--reuse-build` to repeat a check without rebuilding.

To capture Settings at 460 and 530 points with simulated credentials, create `.build/SettingsCheck` and run `bash scripts/test.sh`.

After an explicitly authorized installation, inspect genuine FIT and GPX files in Finder. Verify each style at Flat and 45°, full-route framing, start/finish markers, segment gaps, labels, buildings at close zoom, readable attribution, pan/zoom/rotation, Fit Route, keyboard controls, resizing, rapid file switches, offline status, and recovery. Test both small and large previews. Keep missing-token, rejected-token, and WebKit process-termination checks separate from successful imagery loading.

The user's build 2 confirmation establishes that the installed preview is working. The full interaction checklist above, independent installations, and platform compatibility checks require their own evidence. Installation, signed distribution, and publication are separate actions.

## Loading diagnostics

The rendered status requires a nonempty viewport and at least one loaded satellite texture when a provider token is configured. A loaded style or label layer alone does not establish imagery availability. Provider failures retain their source, HTTP status when available, and hostname. Content Security Policy failures retain the blocked directive and hostname. Request paths, query strings, tokens, error-message text, and route coordinates are excluded from these diagnostics.

| Symptom | Check |
| --- | --- |
| Generic file icon with no custom overview | Check the installed type declarations and registration using [README troubleshooting](../README.md#generic-file-icon-instead-of-the-route-overview). |
| Blackbird/Satellite choices disabled | Check the signed app’s Settings and test your public token. |
| Route or labels appear over a blank basemap | Confirm the complete current app and embedded helper are installed; inspect `MapImagery` and `MapResources` events. |
| Status zero or a connection failure | No HTTP response was received. Check provider connectivity and the current helper installation. |
| HTTP 401/403 | Verify the dedicated public token and provider account restrictions. |
| Apple Maps snapshot unavailable | Check connectivity and use Fit Route to retry. Local statistics remain available. |

The native extension logs up to three imagery failure snapshots per displayed route under subsystem `com.nearfuturelaboratory.fitpreview`, category `MapImagery`. `MapResources` logs helper-connection or signing failures. `PreviewLifecycle` logs request preparation and decode failures. Inspect these in Console or filter them together:

```sh
log show --last 10m --style compact --predicate 'subsystem == "com.nearfuturelaboratory.fitpreview" AND (category == "PreviewLifecycle" OR category == "MapImagery" OR category == "MapResources")'
```

A fresh Quick Look preview must be opened after installing updated code. Logs omit filenames, route coordinates, request paths, query strings, token values, and provider error-message text. Encoded custom-protocol URLs are excluded from hostname diagnostics.
