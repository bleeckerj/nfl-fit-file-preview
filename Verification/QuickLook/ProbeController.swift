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
        apple.onStatus = { [weak self, weak container] status in
            guard let self, let container, !self.startedMaps else { return }
            if status.isEmpty {
                self.report("apple PASS snapshot-completed")
                self.beginMaps(container)
            } else if status.contains("unavailable") {
                self.report("apple FAIL snapshot-unavailable")
                self.beginMaps(container)
            }
        }
        report("started fixed-public-route")
        handler(nil)
    }

    private func beginMaps(_ container: RouteMapContainer) {
        startedMaps = true
        guard MapLibreResources().isConfigured else { report("configuration FAIL missing-public-token"); return }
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
