import XCTest

final class RouteElevationTests: XCTestCase {
    func testDeadbandAccumulatesSmallStepsAndResetsAtSegments() {
        var accumulator = RouteElevationAccumulator()
        for (index, altitude) in [0.0, 1, 2, 3, 4, 2, 0].enumerated() {
            accumulator.append(point(index), altitude: altitude)
        }
        accumulator.split()
        accumulator.append(point(100), altitude: 1000)
        accumulator.append(point(101), altitude: 1006)
        let elevation = accumulator.finish()
        XCTAssertEqual(elevation.ascent?.value, 9)
        XCTAssertEqual(elevation.descent?.value, 3)
        XCTAssertEqual(elevation.segments.count, 2)
        XCTAssertLessThan(elevation.distanceMeters, 1000, "Distance must exclude the gap")
    }

    func testMissingAndInvalidElevationsBreakProfileAndSuppressTotals() {
        var accumulator = RouteElevationAccumulator()
        for (index, altitude) in [0.0, 10, nil, 20, 30, Double.nan, -5, -2].enumerated() {
            accumulator.append(point(index), altitude: altitude)
        }
        let elevation = accumulator.finish()
        XCTAssertEqual(elevation.segments.map(\.count), [2, 2, 2])
        XCTAssertEqual(elevation.elevatedPointCount, 6)
        XCTAssertTrue(elevation.hasPartialCoverage)
        XCTAssertTrue(elevation.hasProfile)
        XCTAssertNil(elevation.ascent)
        XCTAssertEqual(elevation.minimum?.value, -5)
        XCTAssertEqual(elevation.maximum?.value, 30)
        XCTAssertGreaterThan(elevation.segments[1][0].distanceMeters, elevation.segments[0][1].distanceMeters)
    }

    func testFlatProfileZeroTotalsAndSinglePoints() {
        var accumulator = RouteElevationAccumulator()
        accumulator.append(point(0), altitude: 0)
        XCTAssertFalse(accumulator.finish().hasProfile)
        accumulator.append(point(1), altitude: 0)
        accumulator.append(point(2), altitude: 0)
        let elevation = accumulator.finish()
        XCTAssertTrue(elevation.hasProfile)
        XCTAssertEqual(elevation.ascent?.value, 0)
        XCTAssertEqual(elevation.descent?.value, 0)
    }

    func testReductionKeepsPeaksEndpointsAndOrder() {
        var points = (0..<10_000).map { ElevationPoint(distanceMeters: Double($0), elevationMeters: 0) }
        points[55] = ElevationPoint(distanceMeters: 55, elevationMeters: 200)
        points[56] = ElevationPoint(distanceMeters: 56, elevationMeters: -20)
        let reduced = ElevationChartGeometry.reduced(points, distance: 10_000, columns: 100)
        XCTAssertEqual(reduced.first, points.first)
        XCTAssertEqual(reduced.last, points.last)
        XCTAssertTrue(reduced.contains(points[55]))
        XCTAssertTrue(reduced.contains(points[56]))
        XCTAssertLessThanOrEqual(reduced.count, 400)
        XCTAssertEqual(reduced.map(\.distanceMeters), reduced.map(\.distanceMeters).sorted())
    }

    func testLargeElevationBearingGPXPreservesSamples() throws {
        let points = (0..<25_000).map {
            "<trkpt lat=\"34\" lon=\"\(-118 + Double($0) / 1_000_000)\"><ele>\($0 % 100)</ele></trkpt>"
        }.joined()
        let xml = "<gpx><trk><trkseg>\(points)</trkseg></trk></gpx>"
        let result = try GPXRouteDecoder.decode(data: Data(xml.utf8), filename: "large.gpx")
        XCTAssertEqual(result.pointCount, 25_000)
        XCTAssertEqual(result.metadata.elevation.elevatedPointCount, 25_000)
        XCTAssertEqual(result.metadata.elevation.segments.first?.count, 25_000)
    }

    private func point(_ index: Int) -> RouteCoordinate {
        RouteCoordinate(latitude: 0, longitude: Double(index) * 0.001)!
    }
}
