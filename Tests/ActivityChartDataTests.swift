import XCTest

final class ActivityChartDataTests: XCTestCase {
    func testIndoorUsesElapsedTimeAndPreservesZeroAndBreaks() {
        let start = Date(timeIntervalSince1970: 2_000)
        var builder = RouteProfileBuilder()
        builder.append(nil, date: start, altitude: nil, power: 0)
        builder.append(nil, date: start.addingTimeInterval(10), altitude: nil, heartRate: 120)
        builder.append(nil, date: start.addingTimeInterval(20), altitude: nil, power: 225)
        builder.split()
        builder.append(nil, date: start.addingTimeInterval(90), altitude: nil, power: 200)
        let chart = ActivityChartData(samples: builder.samples)
        let power = chart.series(.power)
        XCTAssertEqual(chart.availableMetrics, [.power, .heartRate])
        XCTAssertEqual(power.points.map(\.value), [0, 225, 200])
        XCTAssertEqual(power.points.map(\.position), [0, 20, 90])
        XCTAssertEqual(power.segments, [0..<1, 1..<2, 2..<3])
        XCTAssertEqual(power.nearest(to: 18), 1)
        XCTAssertNil(chart.samples[0].coordinate)
    }

    func testDistanceDoesNotBridgeMissingCoordinates() {
        let start = RouteCoordinate(latitude: 0, longitude: 179)!
        let end = RouteCoordinate(latitude: 0, longitude: -179)!
        let distant = RouteCoordinate(latitude: 48, longitude: 1)!
        var builder = RouteProfileBuilder()
        builder.append(start, date: nil, altitude: 0, power: 0)
        builder.append(end, date: nil, altitude: -4, power: 120)
        builder.append(nil, date: nil, altitude: nil, power: 200)
        builder.append(distant, date: nil, altitude: 5, power: 50)
        let chart = ActivityChartData(samples: builder.samples, usesDistance: true)
        let power = chart.series(.power)
        XCTAssertEqual(power.points.map(\.sampleIndex), [0, 1, 3])
        XCTAssertEqual(power.segments, [0..<2, 2..<3])
        XCTAssertEqual(chart.extent, RouteDistance.meters(from: start, to: end), accuracy: 0.001)
        XCTAssertNotNil(RouteThumbnailOutline(segments: [[start, end]]))
        XCTAssertNil(RouteThumbnailOutline(segments: [[start, start]]))
    }
}
