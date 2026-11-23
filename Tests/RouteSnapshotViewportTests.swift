import AppKit
import MapKit
import XCTest

final class RouteSnapshotViewportTests: XCTestCase {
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
        let westPoint = projection.point(for: CLLocationCoordinate2D(latitude: west.latitude, longitude: west.longitude), viewport: rect)
        let eastPoint = projection.point(for: CLLocationCoordinate2D(latitude: east.latitude, longitude: east.longitude), viewport: rect)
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
