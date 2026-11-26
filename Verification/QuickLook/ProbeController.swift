import AppKit
import QuickLookUI
import OSLog

@MainActor
final class ProbeController: NSViewController, @preconcurrency QLPreviewingController {
    private let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "QuickLookVerification")
    private let cases: [(RouteMapStyle, Int)] = [(.blackbird, 0), (.blackbird, 45), (.satellite, 0), (.satellite, 45)]
    private var step = 0
    private var runID = ""
    private var inspecting = false
    private var startedMaps = false
    private let summary = RouteSummary(filename: "public-landmark.gpx", segments: [[
        RouteCoordinate(latitude: 40.77, longitude: -73.97)!, RouteCoordinate(latitude: 40.79, longitude: -73.96)!
    ]], date: nil, distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false)

    override func loadView() {
        view = RoutePreviewView(frame: NSRect(x: 0, y: 0, width: 900, height: 620))
        view.appearance = NSAppearance(named: .aqua)
        preferredContentSize = NSSize(width: 900, height: 620)
    }

    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        guard let text = try? String(contentsOf: url, encoding: .utf8), UUID(uuidString: text) != nil else {
            handler(NSError(domain: "MapVerification", code: 1)); return
        }
        runID = text
        (view as! RoutePreviewView).display(summary)
        guard let container = descendants(view).compactMap({ $0 as? RouteMapContainer }).first,
              let apple = descendants(view).compactMap({ $0 as? RouteMapView }).first else {
            report("setup FAIL"); handler(nil); return
        }
        apple.onStatus = { [weak self, weak container, weak apple] status in
            guard let self, let container, !self.startedMaps else { return }
            if status.isEmpty {
                let parkSamples = apple?.snapshot.map { Self.parkSamples(in: $0.image) } ?? 0
                self.report(parkSamples > 30 ? "apple PASS park-samples=\(parkSamples)" : "apple FAIL missing-park-imagery")
                self.beginMaps(container)
            } else if status.contains("unavailable") {
                self.report("apple FAIL snapshot-unavailable")
                self.beginMaps(container)
            }
        }
        report("started fixed-public-route")
        handler(nil)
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
        guard MapLibreResources().supports(.blackbird) else { report("configuration FAIL missing-public-token"); return }
        container.select(.blackbird)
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
                guard error == nil, map?["loaded"] as? Bool == true, textures > 0,
                      (raster?["viewportWidth"] as? Int ?? 0) > 0,
                      (raster?["viewportHeight"] as? Int ?? 0) > 0,
                      (map?["layers"] as? [String] ?? []).contains("route-line"),
                      (map?["failures"] as? [Any] ?? []).isEmpty else {
                    self.report("\(self.caseName) FAIL invalid-raster-state"); return
                }
                self.report("\(self.caseName) PASS textures=\(textures)")
                self.step += 1
                self.inspecting = false
                if self.step == self.cases.count { self.report("COMPLETE"); renderer.reset() }
                else {
                    renderer.style = self.cases[self.step].0
                    renderer.pitch = self.cases[self.step].1
                    renderer.display(self.summary)
                }
            }
        }
    }

    private var caseName: String { "\(cases[step].0.identifier)-\(cases[step].1)" }
    private func report(_ text: String) { logger.error("run=\(self.runID, privacy: .public) \(text, privacy: .public)") }
    private func descendants(_ view: NSView) -> [NSView] { view.subviews.flatMap { [$0] + descendants($0) } }
}
