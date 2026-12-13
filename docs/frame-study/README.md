# FIT Preview framing study

**Start with 5:4 applied to the view.** Switch between Quick Look and Export with Ridge Loop selected. Try 16:9 with Terrain, then North Ridge in Map at 4:5. Change **Apply ratio to** to **Whole image** and toggle the elevation graph. The dimensions under the preview describe the map or terrain. Save PNG shows the dimensions of the complete file.

## What the current window leaves for the map

[Quick Look](../../Sources/Extension/PreviewViewController.swift) requests 900 × 620 points. [RoutePreviewView](../../Sources/Preview/RoutePreviewView.swift) gives the map the space left after the heading, map controls, chart and details. An offscreen AppKit probe measured the map container in the local debug build with the 110-point chart visible. Finder can choose different window sizes.

| Window (pt) | FIT, closed | FIT, open | Named GPX, closed | Named GPX, open |
| --- | ---: | ---: | ---: | ---: |
| 600 × 480 | 600 × 191 | 600 × 100 | 600 × 172 | 600 × 100 |
| 900 × 620 | 900 × 331 | 900 × 157 | 900 × 312 | 900 × 138 |
| 1200 × 800 | 1200 × 511 | 1200 × 331 | 1200 × 492 | 1200 × 312 |

The study's Quick Look button uses the 900 × 331 FIT proportions with details closed. It draws the same sample scene as Export. The app, Finder extension, entitlements and file associations are outside this experiment.

## Which ratio suits the route?

Both sample routes use synthetic coordinates, elevations, dates and elapsed times. Map uses a top-down relief projection. Terrain reuses the project's [ground mesh and shading](../../WebMap/terrain-ground.ts) and [overview camera](../../WebMap/terrain-camera.ts) with a 1.5× vertical scale. The test runs without a map service, credentials or ride uploads.

The table measures how much of the top-down view the track spans horizontally and vertically. The fit centers the track and adds 24% to its bounds before preserving scale. These percentages describe the route's bounding rectangle. They exclude the details below the view.

| View | Ridge Loop width × height | North Ridge width × height |
| --- | ---: | ---: |
| Quick Look (2.72:1) | 46% × 81% | 14% × 81% |
| 16:9 | 70% × 81% | 22% × 81% |
| 5:4 | 81% × 65% | 31% × 81% |
| 4:5 | 81% × 42% | 49% × 81% |

- **16:9** gives the wide loop the largest bounding rectangle. The graph sits beside the metrics when both are present.
- **5:4** keeps the wide loop close to its largest size and gives the north–south route more width. It has space for a full-width graph.
- **4:5** works best for North Ridge in Map. The terrain camera initially turns elongated models across the screen. Rotate the model to check the fit. Slopes can hide a section of track.

## What the operator saves

With name, distance, elapsed time, ascent and graph selected, the two approaches produce different files. Each row uses the same route and camera angle.

| Selection | View locked, PNG size | Whole image locked, PNG size | View inside that fixed PNG |
| --- | ---: | ---: | ---: |
| 16:9 | 2400 × 1698 | 2400 × 1350 | 2400 × 1002 |
| 5:4 | 2400 × 2492 | 2400 × 1920 | 2400 × 1348 |
| 4:5 | 1920 × 2858 | 1920 × 2400 | 1920 × 1942 |

Use **View** to preserve the map or terrain composition when adding details. Use **Whole image** when a destination requires an exact image ratio. With all details off, the two modes produce identical dimensions.

Save PNG uses the displayed canvas at its full pixel size. The selected values and graph are visible in the pixels. There are no interactive controls or source coordinates in the file. The name is editable and long names shorten with an ellipsis. Date and descent start off. The unit selector affects distance, climbing totals and the profile scale.

## Native work to review separately

The browser study supports automatic framing and terrain rotation in 15° increments. Panning, zooming and changing tilt remain outside the study.

I recommend keeping the quick inspection window and providing a separate, resizable export view with the settings beside the image. Carry over the current style and camera. In overview, fit the entire route or terrain again after a shape change. For a manually positioned camera, preserve its center, rotation and tilt, keep Fit Route or Reset View available, and show the exact framing before saving.

- [FITRouteDecoder](../../Sources/Core/FITRouteDecoder.swift) selects timer time first. Retain elapsed time independently. For a paused ride with a 55-minute timer and a 65-minute elapsed duration, Elapsed should show 1:05:00. Disable missing fields, keep true zeroes, mark estimates and preserve gaps in the graph. Default to the Mac's units.
- [App](../../Configuration/App.entitlements) and [extension](../../Configuration/Extension.entitlements) currently declare read-only user-selected file access. Test a save panel in the containing app, including cancel, overwrite and permission handling. Verify Quick Look handoff and whether it can preserve the current camera. The [example exporter](../../Tools/RouteExamples/RouteExampleImage.swift) is a separate fixed-size tool.
- Check each provider's image export terms, required attribution and artwork before enabling its style. Verify native Apple Maps, Relief, Blackbird, Satellite and Terrain separately, including tile failures, long tracks and missing elevation. Keep a failed or incomplete render from silently replacing the requested view.

## Repeat the review

From the repository root with dependencies installed, run `node docs/frame-study/build.mjs` and `node --test docs/frame-study/layout.test.mjs`. The isolated site builds under `.build/FrameStudy/site`. Use Server Control to inspect the existing `fit-frame-study` recipe first. Its page is at `/` and the alignment checks run at `/checks.html`.

The sizing test covers 768 combinations. In the Codex in-app browser the largest measured difference in panel alignment, button position, center or aspect was 0.033 CSS pixels across 1265 × 761, 900 × 620, 390 × 844 and 320 × 640. These are browser tests. Physical devices and Finder-hosted export remain untested.

## Verified save example

[Open the saved 5:4 terrain PNG](https://imagedelivery.net/gaLGizR3kCgx5yRLtiRIOw/8b2a267e-af2b-4697-8371-483519fda100/public). The in-app browser downloaded the image using Save PNG. Its only PNG chunk types are IHDR, IDAT and IEND.

- Photarium ID `8b2a267e-af2b-4697-8371-483519fda100` in `cf-artifacts`
- 2400 × 1920, 5:4, 1,098,615 bytes
- Description — Ridge Loop with a cyan route across shaded relief, distance, elapsed time, ascent and an elevation profile.
- Alt text — A cyan route loops across a gray terrain model above an elevation graph. Ridge Loop covers 19.0 mi in 2:48:16 with 8,021 ft of ascent.
- Saved render prompt — Render the Ridge Loop synthetic route in the FIT Preview frame study. Use Terrain, Whole image, 5:4, 2400 × 1920 px, default camera and US units. Include name, distance, elapsed time, ascent and the elevation graph. Omit date, descent and UI controls. Save the canvas as PNG.
- Receipt `d8f801b075e59e0a95e759cc132ebea6c2f85be3f4e836b3d1755054f385fd55`
- SHA-256 `0983fb2038353bacaa68575d5ae83569f10ba4f782c3e0b896b098f2593be00e`

Photarium returned the same saved metadata and exact schema-version-1 receipt. The persisted hash matched the download. The delivery URL returned HTTP 200 with content type image/png.
