import AppKit
import QuickLookUI
import OSLog

@MainActor
final class ProbeController: NSViewController, @preconcurrency QLPreviewingController {
    private let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "QuickLookVerification")
    private var cases: [(RouteMapStyle, Int)] = [(.relief, 0)]
    private var step = 0
    private var runID = ""
    private var inspecting = false
    private var startedMaps = false
    private var terrainRenderers: [MapLibreRouteMapView] = []
    private let summary = RouteSummary(filename: "public-landmark.gpx", segments: [[
        RouteCoordinate(latitude: 40.77, longitude: -73.97)!, RouteCoordinate(latitude: 40.79, longitude: -73.96)!
    ]], date: nil, distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false)

    override func loadView() {
        view = RoutePreviewView(frame: NSRect(x: 0, y: 0, width: 900, height: 620),
                                openRoute: MapResourceConnection.openRoute)
        view.appearance = NSAppearance(named: .aqua)
        preferredContentSize = NSSize(width: 900, height: 620)
    }

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        let options = (try? String(contentsOf: url, encoding: .utf8))?.split(whereSeparator: \.isWhitespace)
        guard let identifier = options?.first, UUID(uuidString: String(identifier)) != nil else {
            handler(NSError(domain: "MapVerification", code: 1)); return
        }
        runID = String(identifier)
        (view as! RoutePreviewView).display(summary, url: url)
        if options?.dropFirst().first == "--public" {
            let button = descendants(view).compactMap { $0 as? RouteOpenButton }.first
            button?.performClick(nil)
            MapResourceConnection.openFileAccessSettings { [weak self] opened in
                if !opened { self?.report("file-access-handoff FAIL") }
            }
        }
        if options?.dropFirst().first == "--live-providers" {
            cases += [(.blackbird, 0), (.blackbird, 45), (.satellite, 0), (.satellite, 45)]
            let store = MapboxStore.shared
            if store.activeToken != nil,
               UserDefaults(suiteName: MapboxKeychain.preferencesGroup)?.data(forKey: "mapboxVerification") != nil {
                report("shared-keychain-and-preferences PASS")
            } else { report("shared-keychain-and-preferences FAIL") }
            MapboxSettingsLink.openContainer(identifier: "com.nearfuturelaboratory.fitpreview.mapcheck",
                link: URL(string: "fitpreview-mapcheck://settings/\(runID)")!, activate: false) { [weak self] in
                self?.report("settings-handoff blocked")
                self?.checkSettingsFallback()
            }
        }
        guard let container = descendants(view).compactMap({ $0 as? RouteMapContainer }).first,
              let apple = descendants(view).compactMap({ $0 as? RouteMapView }).first else {
            report("setup FAIL"); handler(nil); return
        }
        apple.onStatus = { [weak self, weak container, weak apple] status in
            guard let self, let container, !self.startedMaps else { return }
            if status.isEmpty {
                let parkSamples = apple?.snapshot.map { Self.parkSamples(in: $0.image) } ?? 0
                self.report(parkSamples > 30 ? "apple PASS park-samples=\(parkSamples)" : "apple FAIL missing-park-imagery")
                if let apple {
                    let frame = RouteFrame(self.summary)
                    let data = try? FrameDrawing.png(frame, map: apple.capture(size: frame.viewSize))
                    if apple.pitch == 45, let model = apple.snapshot?.projection {
                        let tilted = model.depth != .zero && abs(model.cross.width) > abs(model.scale.width)
                        self.report(tilted && data != nil ? "apple-camera-export PASS" : "apple-camera-export FAIL")
                        container.fitRoute()
                        self.beginMaps(container)
                        return
                    }
                    self.report(data != nil ? "export-apple PASS" : "export-apple FAIL")
                    apple.setPitch(45)
                    apple.rotate(90)
                    return
                }
                self.beginMaps(container)
            } else if status.contains("unavailable") {
                self.report("apple FAIL snapshot-unavailable")
                self.beginMaps(container)
            }
        }
        report("started fixed-public-route")
        handler(nil)
    }

    private func checkSettingsFallback() {
        // The test host has a separate identifier. Both production actions must show the directions.
        guard let container = descendants(view).compactMap({ $0 as? RouteMapContainer }).first else {
            report("settings-fallback FAIL no-container"); return
        }
        let menus = descendants(container.controls).compactMap { $0 as? MapStylePicker }
        guard menus.count == 2 else { report("settings-fallback FAIL no-menus"); return }
        for menu in menus {
            let selected = menu.selectedTag()
            guard menu.itemTitles.contains("Mapbox verified"),
                  menu.item(withTitle: "Blackbird")?.isEnabled == true,
                  menu.item(withTitle: "Satellite")?.isEnabled == true else {
                report("settings-fallback FAIL status"); return
            }
            menu.selectItem(withTitle: "Mapbox Settings…")
            guard menu.sendAction(menu.action, to: menu.target), menu.selectedTag() == selected,
                  descendants(container).contains(where: {
                      ($0 as? NSTextField)?.stringValue == MapboxSettingsLink.directions && !$0.isHidden
                  }) else { report("settings-fallback FAIL directions"); return }
        }
        report("settings-fallback PASS")
    }

    private static func parkSamples(in image: NSImage) -> Int {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return 0 }
        let bitmap = NSBitmapImageRep(cgImage: cgImage)
        var count = 0
        for row in 0..<64 {
            for column in 0..<64 {
                let x = column * bitmap.pixelsWide / 64
                let y = row * bitmap.pixelsHigh / 64
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                if color.greenComponent > color.redComponent + 0.04,
                   color.greenComponent > color.blueComponent + 0.04 { count += 1 }
            }
        }
        return count
    }

    private func beginMaps(_ container: RouteMapContainer) {
        startedMaps = true
        if cases.count > 1 && !MapLibreResources().supports(.blackbird) {
            report("configuration FAIL missing-public-token"); return
        }
        container.select(.relief)
        guard let renderer = descendants(view).compactMap({ $0 as? MapLibreRouteMapView }).first else {
            report("setup FAIL missing-renderer"); return
        }
        renderer.onState = { [weak self, weak renderer] state in
            guard let self, let renderer, state == "rendered", !self.inspecting, self.step < self.cases.count else { return }
            self.inspecting = true
            renderer.diagnostics { [weak self, weak renderer] value, error in
                guard let self, let renderer else { return }
                let map = (value as? [String: Any])?["map"] as? [String: Any]
                let raster = map?["raster"] as? [String: Any]
                let textures = raster?["texturedTiles"] as? Int ?? 0
                let relief = self.cases[self.step].0 == .relief
                guard error == nil, map?["loaded"] as? Bool == true,
                      relief ? (map?["reliefRoads"] as? Int ?? 0) > 0 : textures > 0,
                      (raster?["viewportWidth"] as? Int ?? 0) > 0,
                      (raster?["viewportHeight"] as? Int ?? 0) > 0,
                      (map?["layers"] as? [String] ?? []).contains("route-line"),
                      (map?["failures"] as? [Any] ?? []).isEmpty else {
                    self.report("\(self.caseName) FAIL invalid-raster-state"); return
                }
                self.report("\(self.caseName) PASS")
                Task {
                    await self.checkCapture(renderer, name: self.caseName)
                    if relief { self.checkCamera(renderer) } else { self.advance(renderer) }
                }
            }
        }
    }

    private func checkCamera(_ renderer: MapLibreRouteMapView) {
        renderer.setOrbit(summary.start)
        renderer.rotate(30)
        renderer.setPitch(38)
        renderer.setPlaceNames(false)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self, weak renderer] in
            guard let self, let renderer else { return }
            renderer.diagnostics { [weak self, weak renderer] value, _ in
                guard let self, let renderer else { return }
                let map = (value as? [String: Any])?["map"] as? [String: Any]
                let centered = map?["orbitCentered"] as? Bool ?? false
                let pitch = map?["pitch"] as? Double ?? -1
                let bearing = map?["bearing"] as? Double ?? -1
                let labels = map?["placeNames"] as? Bool ?? true
                guard centered, abs(pitch - 38) < 0.1, abs(bearing - 30) < 0.1, !labels else {
                    self.report("relief-camera FAIL orbit-controls centered=\(centered) pitch=\(pitch) bearing=\(bearing) labels=\(labels)")
                    self.advance(renderer)
                    return
                }
                renderer.fitRoute()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self, weak renderer] in
                    guard let self, let renderer else { return }
                    renderer.diagnostics { [weak self, weak renderer] value, _ in
                        guard let self, let renderer else { return }
                        let map = (value as? [String: Any])?["map"] as? [String: Any]
                        let passed = map?["orbitCentered"] as? Bool == false
                            && abs(map?["pitch"] as? Double ?? -1) < 0.1
                            && abs(map?["bearing"] as? Double ?? -1) < 0.1
                        self.report(passed ? "relief-camera PASS" : "relief-camera FAIL reset")
                        self.advance(renderer)
                    }
                }
            }
        }
    }

    private func advance(_ renderer: MapLibreRouteMapView) {
        step += 1
        inspecting = false
        if step == cases.count {
            renderer.reset()
            checkTerrain(longRoute: false)
        } else {
            renderer.style = cases[step].0
            renderer.pitch = cases[step].1
            renderer.display(summary)
        }
    }

    private func checkCapture(_ renderer: MapLibreRouteMapView, name: String) async {
        let size = CGSize(width: 2400, height: (2400 * renderer.bounds.height / renderer.bounds.width).rounded())
        let image = try? await renderer.capture(size: size)
        let pixels = image?.representations.first
        let valid = pixels?.pixelsWide == Int(size.width) && pixels?.pixelsHigh == Int(size.height)
        report("export-\(name) " + (valid ? "PASS" : "FAIL"))
    }

    private func checkTerrain(longRoute: Bool) {
        let coordinates = longRoute ? [(48.1, -123.0), (44.26, -71.31)] :
            [(44.262, -71.301), (44.265, -71.311), (44.269, -71.316), (44.272, -71.303)]
        let route = RouteSummary(filename: "public-terrain.gpx", segments: [coordinates.compactMap {
            RouteCoordinate(latitude: $0.0, longitude: $0.1)
        }], date: nil, distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false)
        let name = longRoute ? "terrain-long" : "terrain-steep"
        let terrain = MapLibreRouteMapView(rendersTerrain: true)
        terrain.frame = NSRect(x: 0, y: 0, width: 840, height: 480)
        view.addSubview(terrain)
        terrainRenderers.append(terrain)
        terrain.onState = { [weak self, weak terrain] state in
            guard let self, let terrain else { return }
            if state == "unavailable" { self.report("\(name) FAIL unavailable"); return }
            guard state == "rendered" else { return }
            terrain.setTerrainHeight(2)
            terrain.setCursor(route.start)
            terrain.fitRoute()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self, weak terrain] in
                guard let self, let terrain else { return }
                terrain.diagnostics { [weak self, weak terrain] value, error in
                    guard let self, let terrain, error == nil, let result = value as? [String: Any],
                          (result["triangles"] as? Int ?? 0) > 0, (result["width"] as? Int ?? 0) > 10,
                          (result["relief"] as? Double ?? 0) > 80, result["height"] as? Int == 2,
                          result["cursorVisible"] as? Bool == true else { self?.report("\(name) FAIL missing-mesh"); return }
                    self.report("\(name) PASS")
                    if longRoute {
                        Task {
                            await self.checkCapture(terrain, name: name)
                            self.finishTerrain(terrain, longRoute: true)
                        }
                        return
                    }
                    self.checkBackgrounds(.relief, in: terrain) {
                        if self.cases.count > 1 { self.checkTerrainSurface(.satellite, in: terrain) }
                        else { self.finishTerrain(terrain, longRoute: false) }
                    }
                }
            }
        }
        terrain.display(route)
    }

    private func checkTerrainSurface(_ style: RouteMapStyle, in terrain: MapLibreRouteMapView) {
        terrain.setTerrainSurface(style)
        waitForTerrainSurface(style, in: terrain, attempts: 30)
    }

    private func waitForTerrainSurface(_ style: RouteMapStyle, in terrain: MapLibreRouteMapView, attempts: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self, weak terrain] in
            guard let self, let terrain else { return }
            terrain.diagnostics { [weak self, weak terrain] value, _ in
                guard let self, let terrain else { return }
                let result = value as? [String: Any]
                if result?["surface"] as? String == style.identifier,
                   result?["height"] as? Int == 2, result?["cursorVisible"] as? Bool == true {
                    self.report("terrain-\(style.identifier) PASS")
                    self.checkBackgrounds(style, in: terrain) {
                        if style == .satellite { self.checkTerrainSurface(.blackbird, in: terrain) }
                        else { self.finishTerrain(terrain, longRoute: false) }
                    }
                } else if attempts > 1 {
                    self.waitForTerrainSurface(style, in: terrain, attempts: attempts - 1)
                } else {
                    self.report("terrain-\(style.identifier) FAIL missing-imagery")
                    self.finishTerrain(terrain, longRoute: false)
                }
            }
        }
    }

    private func checkBackgrounds(_ style: RouteMapStyle, in terrain: MapLibreRouteMapView,
                                  choices: ArraySlice<TerrainBackground> = TerrainBackground.allCases[...],
                                  completion: @escaping () -> Void) {
        guard let choice = choices.first else {
            report("backgrounds-\(style.identifier) PASS")
            completion()
            return
        }
        terrain.terrainBackground = choice
        terrain.diagnostics { value, error in
            guard error == nil, let state = value as? [String: Any],
                  state["surface"] as? String == style.identifier, state["background"] as? String == choice.rawValue,
                  state["height"] as? Int == 2, state["cursorVisible"] as? Bool == true,
                  choice != .void || state["animating"] as? Bool == false else {
                self.report("backgrounds-\(style.identifier) FAIL \(choice.rawValue)")
                completion()
                return
            }
            self.checkBackgrounds(style, in: terrain, choices: choices.dropFirst(), completion: completion)
        }
    }

    private func finishTerrain(_ terrain: MapLibreRouteMapView, longRoute: Bool) {
        terrain.reset()
        terrain.removeFromSuperview()
        if longRoute { report("COMPLETE") } else { checkTerrain(longRoute: true) }
    }

    private var caseName: String { "\(cases[step].0.identifier)-\(cases[step].1)" }
    private func report(_ text: String) { logger.error("run=\(self.runID, privacy: .public) \(text, privacy: .public)") }
    private func descendants(_ view: NSView) -> [NSView] { view.subviews.flatMap { [$0] + descendants($0) } }
}
