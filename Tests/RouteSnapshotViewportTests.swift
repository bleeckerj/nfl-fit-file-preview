import AppKit
import MapKit
import XCTest

private final class HeldSnapshots: AppleMapSnapshotLoading {
    var requests = [AppleMapSnapshotRequest]()
    var onRequest: (() -> Void)?
    private var reply: ((AppleMapImage?) -> Void)?
    func load(_ request: AppleMapSnapshotRequest, completion: @escaping (AppleMapImage?) -> Void) {
        requests.append(request)
        reply = completion
        onRequest?()
    }
    func cancel() { reply = nil }
    func complete() throws {
        let request = try XCTUnwrap(requests.last)
        let image = NSImage(size: request.size, flipped: false) { rect in
            NSColor.systemTeal.setFill()
            rect.fill()
            return true
        }
        let completion = try XCTUnwrap(reply)
        reply = nil
        completion(AppleMapImage(image: image, projection: .fitted(to: try XCTUnwrap(request.viewport))))
    }
}

final class RouteSnapshotViewportTests: XCTestCase {
    @MainActor
    func testTiltDragKeepsCenterAndLatestCameraWins() async throws {
        let client = HeldSnapshots()
        let view = RouteMapView(frame: NSRect(x: 0, y: 0, width: 900, height: 500), client: client)
        let window = NSPanel(contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.contentView = view
        defer { view.reset(); window.contentView = nil }
        let point = try XCTUnwrap(RouteCoordinate(latitude: 40.78, longitude: -73.97))
        let initial = expectation(description: "First request")
        client.onRequest = { initial.fulfill() }
        view.display(RouteSummary(filename: "park.gpx", segments: [[point, point]], date: nil,
                                  distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false))
        view.layoutSubtreeIfNeeded()
        await fulfillment(of: [initial], timeout: 2)
        client.onRequest = nil
        let before = try XCTUnwrap(view.viewport)
        func drag(_ type: NSEvent.EventType, _ y: Double) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(with: type, location: NSPoint(x: 250, y: y), modifierFlags: .command,
                timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
        }
        view.mouseDown(with: try drag(.leftMouseDown, 100))
        view.mouseDragged(with: try drag(.leftMouseDragged, 280))
        view.mouseUp(with: try drag(.leftMouseUp, 280))
        for modifier in [CGEventFlags.maskAlternate, .maskControl] {
            let scroll = try cameraScroll(1, flags: modifier)
            let previous = view.heading
            view.scrollWheel(with: scroll)
            XCTAssertNotEqual(view.heading, previous)
            XCTAssertEqual(view.viewport?.width, before.width)
            XCTAssertEqual(view.viewport?.midX, before.midX)
            XCTAssertEqual(view.viewport?.midY, before.midY)
        }
        view.rotate(270 - view.heading)
        try client.complete()
        XCTAssertThrowsError(try view.capture(size: view.bounds.size))
        XCTAssertEqual(client.requests.last?.pitch, 45)
        XCTAssertEqual(client.requests.last?.heading, 270)
        XCTAssertEqual(view.viewport?.midX, before.midX)
        XCTAssertEqual(view.viewport?.midY, before.midY)
        try client.complete()
        XCTAssertNoThrow(try view.capture(size: view.bounds.size))
        view.setPitch(90)
        XCTAssertEqual(view.pitch, 60)
        view.fitRoute()
        XCTAssertEqual(view.pitch, 0)
        XCTAssertEqual(view.heading, 0)
    }

    func testPanAtQuarterTurn() {
        let source = MKMapRect(x: 5000, y: 7000, width: 800, height: 500)
        let size = NSSize(width: 800, height: 500)
        let model = AppleMapProjection.calibrated(viewport: source) { p in
            CGPoint(x: 0.5 + (p.y - source.midY) / 800, y: 0.5 + (p.x - source.midX) / 500)
        }
        let moved = RouteSnapshotViewport.pan(source, delta: NSPoint(x: 30, y: -40), size: size, projection: model)
        XCTAssertEqual(moved.midY, source.midY - 30, accuracy: 0.001)
        XCTAssertEqual(moved.midX, source.midX + 40, accuracy: 0.001)
    }

    @MainActor
    func testDragMovesLoadedMapBeforeRefreshAndProtectsExport() async throws {
        let size = CGSize(width: 2400, height: 1920)
        let client = HeldSnapshots()
        let view = RouteMapView(frame: NSRect(x: 0, y: 0, width: 600, height: 480), client: client)
        let panel = NSPanel(contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.contentView = view
        defer { view.reset(); panel.contentView = nil }
        let loaded = expectation(description: "Initial map requested")
        client.onRequest = { loaded.fulfill() }
        view.exportSize = size
        let points = [RouteCoordinate(latitude: 40.77, longitude: -73.97)!,
                      RouteCoordinate(latitude: 40.79, longitude: -73.96)!]
        view.display(RouteSummary(filename: "park.gpx", segments: [points], date: nil,
                                  distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false))
        view.layoutSubtreeIfNeeded()
        await fulfillment(of: [loaded], timeout: 2)
        client.onRequest = nil
        let canvas = try XCTUnwrap(view.layer?.sublayers?.compactMap { $0 as? RouteSnapshotCanvas }.first)
        let buttons = try XCTUnwrap(view.subviews.compactMap { $0 as? NSStackView }.first)
        let buttonFrame = buttons.frame
        let initial = try XCTUnwrap(view.viewport)

        func mouse(_ type: NSEvent.EventType, _ dx: CGFloat, _ dy: CGFloat) throws -> NSEvent {
            let point = view.convert(NSPoint(x: 300 + dx, y: 240 + dy), to: nil)
            return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                                                    timestamp: 0, windowNumber: panel.windowNumber,
                                                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
        }
        let placeholder = canvas.frame
        canvas.displayIfNeeded()
        view.mouseDown(with: try mouse(.leftMouseDown, 0, 0))
        view.mouseDragged(with: try mouse(.leftMouseDragged, 25, 10))
        XCTAssertEqual(canvas.frame.minX - placeholder.minX, 25, accuracy: 0.01)
        XCTAssertFalse(canvas.needsDisplay())
        try client.complete()
        XCTAssertEqual(canvas.frame.midX - view.bounds.midX, 25, accuracy: 0.01)
        XCTAssertEqual(canvas.frame.midY - view.bounds.midY, 10, accuracy: 0.01)
        view.mouseDragged(with: try mouse(.leftMouseDragged, 0, 0))
        let original = canvas.frame
        XCTAssertTrue(original.contains(view.bounds))
        canvas.displayIfNeeded()
        XCTAssertNotNil(canvas.contents)
        for (x, y) in [(48.25, -20.75), (-14, 35), (32, 18)] {
            view.mouseDragged(with: try mouse(.leftMouseDragged, x, y))
            XCTAssertFalse(canvas.needsDisplay(), "Moving a loaded map should reuse the rendered route")
            XCTAssertTrue(canvas.animationKeys()?.isEmpty ?? true)
            XCTAssertEqual(canvas.frame.minX - original.minX, x, accuracy: 0.01)
            XCTAssertEqual(canvas.frame.minY - original.minY, y, accuracy: 0.01)
            XCTAssertEqual(buttons.frame, buttonFrame)
            XCTAssertTrue(canvas.frame.contains(view.bounds))
            XCTAssertEqual(client.requests.count, 1)
            XCTAssertThrowsError(try view.capture(size: size))
        }
        let moved = canvas.frame
        view.mouseUp(with: try mouse(.leftMouseUp, 32, 18))
        XCTAssertEqual(client.requests.count, 2)
        XCTAssertEqual(canvas.frame, moved)
        XCTAssertThrowsError(try view.capture(size: size))
        try client.complete()
        let refreshed = try XCTUnwrap(client.requests.last?.viewport)
        XCTAssertEqual(refreshed.midX, initial.midX - 32 * initial.width / 600, accuracy: 0.001)
        XCTAssertEqual(refreshed.midY, initial.midY + 18 * initial.height / 480, accuracy: 0.001)
        XCTAssertEqual(try view.capture(size: size).size, size)

        view.mouseDown(with: try mouse(.leftMouseDown, 0, 0))
        view.mouseDragged(with: try mouse(.leftMouseDragged, 140, 0))
        view.mouseDragged(with: try mouse(.leftMouseDragged, 170, 0))
        XCTAssertEqual(client.requests.count, 3)
        view.mouseDragged(with: try mouse(.leftMouseDragged, -10, 0))
        let reversed = canvas.frame
        try client.complete()
        XCTAssertEqual(canvas.frame, reversed)
        view.mouseDragged(with: try mouse(.leftMouseDragged, -140, 0))
        view.mouseDragged(with: try mouse(.leftMouseDragged, -155, 0))
        try client.complete()
        XCTAssertEqual(canvas.frame.minX - original.minX, -15, accuracy: 0.01)
        XCTAssertThrowsError(try view.capture(size: size))
        view.mouseUp(with: try mouse(.leftMouseUp, -155, 0))
        try client.complete()
        XCTAssertEqual(try view.capture(size: size).size, size)
    }

    func testPaddedMapRetainsExportDensityAndWrapsWhileDragging() throws {
        let visible = MKMapRect(x: -390, y: 3000, width: 800, height: 640)
        let bounds = NSRect(x: 0, y: 0, width: 600, height: 480)
        let source = RouteSnapshotViewport.padded(visible, size: CGSize(width: 1200, height: 960))
        XCTAssertEqual(source.size.width, 1600, accuracy: 0.01)
        XCTAssertEqual(source.size.width / source.viewport.width, 1.5, accuracy: 0.001)
        XCTAssertNotNil(AppleMapSnapshotRequest(viewport: source.viewport, size: source.size, dark: false).viewport)
        let projection = AppleMapProjection(center: CGPoint(x: 0.5, y: 0.5),
                                            scale: CGSize(width: 0.96 / source.viewport.width,
                                                          height: -0.96 / source.viewport.height))
        let before = RouteSnapshotViewport.imageFrame(source.viewport, projection: projection,
                                                     showing: visible, in: bounds)
        let delta = NSPoint(x: 80, y: -35)
        let target = RouteSnapshotViewport.pan(visible, delta: delta, size: before.size, projection: projection)
        let after = RouteSnapshotViewport.imageFrame(source.viewport, projection: projection,
                                                    showing: target, in: bounds)
        XCTAssertTrue(after.contains(bounds))
        XCTAssertEqual(after.minX - before.minX, delta.x, accuracy: 0.001)
        XCTAssertEqual(after.minY - before.minY, delta.y, accuracy: 0.001)
    }

    @MainActor
    func testResizingOverviewKeepsBothEndpointsInsideMap() throws {
        let points = [RouteCoordinate(latitude: 40.77, longitude: -73.97)!, RouteCoordinate(latitude: 40.79, longitude: -73.96)!]
        let summary = RouteSummary(filename: "overview.gpx", segments: [points], date: nil,
                                   distanceMeters: nil, durationSeconds: nil, durationIsElapsed: false)
        let view = RouteMapView(frame: NSRect(x: 0, y: 0, width: 800, height: 500))
        view.display(summary)
        for size in [NSSize(width: 800, height: 500), NSSize(width: 900, height: 250), NSSize(width: 400, height: 700)] {
            view.setFrameSize(size)
            view.layout()
            let rect = try XCTUnwrap(view.viewport)
            for coordinate in points {
                XCTAssertTrue(rect.contains(MKMapPoint(CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude))))
            }
        }
        XCTAssertTrue(view.clipsToBounds)
        view.reset()
    }

    func testFitPreservesDateLineRouteAndViewportAspect() throws {
        let points = [RouteCoordinate(latitude: 10, longitude: 179)!, RouteCoordinate(latitude: 11, longitude: -179)!]
        let bounds = try XCTUnwrap(RouteBounds(segments: [points]))
        for size in [NSSize(width: 800, height: 500), NSSize(width: 400, height: 700)] {
            let rect = RouteSnapshotViewport.fit(bounds, size: size)
            XCTAssertLessThan(rect.width, MKMapSize.world.width / 20)
            XCTAssertEqual(rect.width / rect.height, size.width / size.height, accuracy: 0.001)
            XCTAssertGreaterThan(rect.height, 0)
        }
    }

    func testZoomKeepsCenterAndClampsMinimumScale() {
        let rect = MKMapRect(x: 1000, y: 2000, width: 800, height: 500)
        let zoomed = RouteSnapshotViewport.zoom(rect, factor: 0.5)
        XCTAssertEqual(zoomed.midX, rect.midX, accuracy: 0.001)
        XCTAssertEqual(zoomed.midY, rect.midY, accuracy: 0.001)
        XCTAssertEqual(zoomed.width, 400)
        XCTAssertGreaterThanOrEqual(RouteSnapshotViewport.zoom(rect, factor: 0.000001).width, 32)
    }

    func testRouteProjectionWrapsPointsAcrossDateLine() throws {
        let west = RouteCoordinate(latitude: 10, longitude: 179)!
        let east = RouteCoordinate(latitude: 11, longitude: -179)!
        let bounds = try XCTUnwrap(RouteBounds(segments: [[west, east]]))
        let rect = RouteSnapshotViewport.fit(bounds, size: NSSize(width: 800, height: 500))
        let projection = AppleMapProjection.fitted(to: rect)
        let westPoint = try XCTUnwrap(projection.point(for: CLLocationCoordinate2D(latitude: west.latitude, longitude: west.longitude), viewport: rect))
        let eastPoint = try XCTUnwrap(projection.point(for: CLLocationCoordinate2D(latitude: east.latitude, longitude: east.longitude), viewport: rect))
        XCTAssertTrue((0...1).contains(westPoint.x))
        XCTAssertTrue((0...1).contains(eastPoint.x))
        XCTAssertLessThan(westPoint.x, eastPoint.x)
        XCTAssertLessThan(westPoint.y, eastPoint.y)
    }

    func testDragMovesMapWithPointerAndWrapsDateLine() {
        let rect = MKMapRect(x: 1000, y: 2000, width: 800, height: 500)
        let panned = RouteSnapshotViewport.pan(rect, delta: NSPoint(x: 80, y: 50), size: NSSize(width: 800, height: 500))
        XCTAssertEqual(panned.minX, 920, accuracy: 0.001)
        XCTAssertEqual(panned.minY, 2050, accuracy: 0.001)
        let wrapped = RouteSnapshotViewport.pan(rect, delta: NSPoint(x: MKMapSize.world.width, y: 0), size: NSSize(width: 800, height: 500))
        XCTAssertEqual(wrapped.midX, rect.midX, accuracy: 0.001)
    }
}
