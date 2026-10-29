import AppKit
import XCTest
import WebKit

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
    func testBundledWorkerDrawsLocalRouteWithoutProviderToken() async throws {
        let resources = MapLibreResources()
        XCTAssertNotNil(resources.html, "The test bundle must include generated map resources")
        let configuration = WKWebViewConfiguration()
        // XCTest's background window has no display frames. Drive only this test's rendering clock.
        configuration.userContentController.addUserScript(WKUserScript(source:
            "window.requestAnimationFrame = callback => setTimeout(() => callback(performance.now()), 16); window.cancelAnimationFrame = clearTimeout;",
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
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
