import AppKit
import XCTest
import WebKit

func cameraScroll(_ delta: Int32, flags: CGEventFlags, units: CGScrollEventUnit = .line) throws -> NSEvent {
    let event = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: units, wheelCount: 1,
                                      wheel1: delta, wheel2: 0, wheel3: 0))
    event.flags = flags
    // Both borderless test windows start at the screen origin. Keep the event
    // inside the map regardless of the actual mouse position.
    event.location = CGPoint(x: 100, y: CGDisplayBounds(CGMainDisplayID()).height - 100)
    return try XCTUnwrap(NSEvent(cgEvent: event))
}

final class MapLibrePayloadTests: XCTestCase {
    func testDateLineSegmentsAndSinglePoints() throws {
        let summary = RouteSummary(filename: "private.fit", segments: [
            [RouteCoordinate(latitude: 10, longitude: 179)!, RouteCoordinate(latitude: 11, longitude: -179)!],
            [RouteCoordinate(latitude: 12, longitude: -178)!]
        ], date: nil, distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false)
        let payload = try XCTUnwrap(MapLibreRoutePayload(summary))
        XCTAssertEqual(payload.segments.map(\.count), [2, 1])
        XCTAssertEqual(abs(payload.segments[0][1][0] - payload.segments[0][0][0]), 2, accuracy: 0.001)
        XCTAssertLessThan(payload.bounds[1][0] - payload.bounds[0][0], 4)
        let json = String(data: try JSONEncoder().encode(payload), encoding: .utf8)!
        XCTAssertFalse(json.contains("private"))
        XCTAssertFalse(json.contains("filename"))
    }
    func testLargeRouteRetainsEveryPointAndEmptyRouteIsAbsent() throws {
        let points = (0..<25000).map { RouteCoordinate(latitude: 34 + Double($0) / 100000, longitude: -118)! }
        let summary = RouteSummary(filename: "large.fit", segments: [points], date: nil,
            distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false)
        XCTAssertEqual(try XCTUnwrap(MapLibreRoutePayload(summary)).segments[0].count, 25000)
        let empty = RouteSummary(filename: "indoor.fit", segments: [], date: nil,
            distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false)
        XCTAssertNil(MapLibreRoutePayload(empty))
    }
}

@MainActor
final class MapLibreWebViewTests: XCTestCase {
    func testScrollRotatesUnpinnedViewAroundItsCenter() async throws {
        let view = MapLibreRouteMapView()
        view.allowsUnconfiguredMap = true
        view.frame = NSRect(x: 0, y: 0, width: 360, height: 640)
        let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = view
        defer { view.reset(); window.contentView = nil }
        let a = try XCTUnwrap(RouteCoordinate(latitude: 34, longitude: -118))
        let b = try XCTUnwrap(RouteCoordinate(latitude: 34.02, longitude: -118.01))
        let rendered = expectation(description: "Portrait route")
        rendered.assertForOverFulfill = false
        view.onState = { if $0 == "rendered" { rendered.fulfill() } }
        view.display(RouteSummary(filename: "route.tcx", segments: [[a, b]], date: nil,
            distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false))
        await fulfillment(of: [rendered], timeout: 20)
        let web = try XCTUnwrap(view.subviews.compactMap { $0 as? WKWebView }.first)
        func camera() async throws -> [Double] {
            let result = try await web.evaluateJavaScript("""
                (() => {
                  const { bearing, pitch, zoom } = window.routeMap.diagnostics();
                  const box = document.querySelector('.route-cursor').getBoundingClientRect();
                  return [bearing, pitch, zoom, box.x + box.width / 2 - innerWidth / 2,
                    box.y + box.height / 2 - innerHeight / 2];
                })()
                """)
            return try XCTUnwrap(result as? [Double])
        }
        view.setCursor(a)
        let initial = try await camera()
        web.scrollWheel(with: try cameraScroll(-3, flags: .maskControl))
        let rotated = try await camera()
        XCTAssertEqual(rotated[0], 15, accuracy: 0.01)
        XCTAssertEqual(rotated[2], initial[2], accuracy: 0.001)
        XCTAssertNil(view.orbitPoint)

        // Move away from the overview, then release the anchor before scrolling.
        view.setOrbit(a)
        view.setOrbit(nil)
        view.setPitch(25)
        web.scrollWheel(with: try cameraScroll(20, flags: .maskAlternate, units: .pixel))
        let moved = try await camera()
        XCTAssertEqual(moved[0], 10, accuracy: 0.01)
        XCTAssertEqual(moved[1], 25, accuracy: 0.01)
        XCTAssertEqual(moved[2], initial[2], accuracy: 0.001)
        XCTAssertEqual(moved[3], 0, accuracy: 1)
        XCTAssertEqual(moved[4], 0, accuracy: 1)
        view.fitRoute()
        let reset = try await camera()
        XCTAssertEqual(reset[0], 0, accuracy: 0.01)
        XCTAssertEqual(reset[1], 0, accuracy: 0.01)
        web.scrollWheel(with: try cameraScroll(3, flags: []))
        var zoomed = try await camera()
        for _ in 0..<40 {
            if abs(zoomed[2] - reset[2]) >= 0.01 { break }
            try await Task.sleep(for: .milliseconds(50))
            zoomed = try await camera()
        }
        XCTAssertNotEqual(zoomed[2], reset[2], accuracy: 0.01)
        XCTAssertEqual(zoomed[0], 0, accuracy: 0.01)
    }

    func testBundledWorkerDrawsLocalRouteWithoutProviderToken() async throws {
        let resources = MapLibreResources()
        XCTAssertNotNil(resources.html, "The test bundle must include generated map resources")
        let configuration = WKWebViewConfiguration()
        // Exercise the production clock in a window without native display frames.
        let view = MapLibreRouteMapView(resources: resources, configuration: configuration)
        view.allowsUnconfiguredMap = true
        view.frame = NSRect(x: 0, y: 0, width: 800, height: 500)
        let window = NSWindow(contentRect: view.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = view
        let rendered = expectation(description: "Bundled MapLibre and Blob worker render route")
        rendered.assertForOverFulfill = false
        view.onState = { if $0 == "rendered" { rendered.fulfill() } }
        let summary = RouteSummary(filename: "geometry-test.fit", segments: [[
            RouteCoordinate(latitude: 34, longitude: -118)!, RouteCoordinate(latitude: 34.01, longitude: -118.01)!
        ]], date: nil, distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false)
        view.display(summary)
        await fulfillment(of: [rendered], timeout: 25)
        let inspected = expectation(description: "Inspect native map state")
        view.diagnostics { value, error in
            XCTAssertNil(error)
            let map = (value as? [String: Any])?["map"] as? [String: Any]
            XCTAssertEqual(map?["loaded"] as? Bool, true)
            XCTAssertEqual(map?["worker"] as? Bool, true)
            XCTAssertEqual(map?["points"] as? Int, 2)
            let raster = map?["raster"] as? [String: Any]
            XCTAssertGreaterThan(raster?["viewportWidth"] as? Int ?? 0, 0)
            XCTAssertGreaterThan(raster?["viewportHeight"] as? Int ?? 0, 0)
            XCTAssertTrue((map?["layers"] as? [String] ?? []).contains("route-line"))
            inspected.fulfill()
        }
        await fulfillment(of: [inspected], timeout: 5)
        let switched = expectation(description: "Latest file and style replace a superseded request")
        switched.assertForOverFulfill = false
        view.onState = { if $0 == "rendered" { switched.fulfill() } }
        view.style = .satellite
        view.display(summary)
        let next = RouteSummary(filename: "next.gpx", segments: [[RouteCoordinate(latitude: 10, longitude: 179)!]],
            date: nil, distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false)
        view.pitch = 45
        view.display(next)
        await fulfillment(of: [switched], timeout: 25)
        let latest = expectation(description: "Inspect latest request")
        view.diagnostics { value, error in
            XCTAssertNil(error)
            let map = (value as? [String: Any])?["map"] as? [String: Any]
            XCTAssertEqual(map?["generation"] as? Int, 3)
            XCTAssertEqual(map?["points"] as? Int, 1)
            XCTAssertEqual(map?["pitch"] as? Int, 45)
            latest.fulfill()
        }
        await fulfillment(of: [latest], timeout: 5)
        view.reset()
        window.orderOut(nil)
        window.contentView = nil
    }
}
