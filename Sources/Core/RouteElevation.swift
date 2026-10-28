import Foundation

struct ElevationPoint: Equatable, Sendable {
    let distanceMeters: Double
    let elevationMeters: Double
}

struct RouteElevation: Sendable {
    var ascent: RouteMetric?
    var descent: RouteMetric?
    var minimum: RouteMetric?
    var maximum: RouteMetric?
    var pointCount = 0
    var elevatedPointCount = 0
    var segments: [[ElevationPoint]] = []
    var distanceMeters = 0.0

    var hasProfile: Bool { segments.contains { $0.count > 1 } }
    var hasPartialCoverage: Bool { elevatedPointCount > 0 && elevatedPointCount < pointCount }
}

/// Keeps distance continuous across chart breaks without measuring the gaps themselves.
struct RouteElevationAccumulator {
    static let verticalDeadbandMeters = 3.0
    private var elevation = RouteElevation()
    private var current: [ElevationPoint] = []
    private var previousCoordinate: RouteCoordinate?
    private var acceptedAltitude: Double?
    private var ascent = 0.0
    private var descent = 0.0
    private var elevatedEdges = 0

    mutating func append(_ coordinate: RouteCoordinate?, altitude: Double?) {
        guard let coordinate else { split(); return }
        if let previousCoordinate {
            elevation.distanceMeters += RouteDistance.meters(from: previousCoordinate, to: coordinate)
        }
        previousCoordinate = coordinate
        elevation.pointCount += 1
        guard let altitude, altitude.isFinite else {
            finishProfileSegment()
            acceptedAltitude = nil
            return
        }
        elevation.elevatedPointCount += 1
        elevation.minimum = RouteMetric(min(elevation.minimum?.value ?? altitude, altitude),
                                        origin: .estimated, allowsNegative: true)
        elevation.maximum = RouteMetric(max(elevation.maximum?.value ?? altitude, altitude),
                                        origin: .estimated, allowsNegative: true)
        if !current.isEmpty { elevatedEdges += 1 }
        current.append(ElevationPoint(distanceMeters: elevation.distanceMeters, elevationMeters: altitude))
        if let anchor = acceptedAltitude {
            let difference = altitude - anchor
            if abs(difference) >= Self.verticalDeadbandMeters {
                if difference > 0 { ascent += difference } else { descent -= difference }
                acceptedAltitude = altitude
            }
        } else {
            acceptedAltitude = altitude
        }
    }

    mutating func split() {
        finishProfileSegment()
        previousCoordinate = nil
        acceptedAltitude = nil
    }

    mutating func finish() -> RouteElevation {
        split()
        if elevation.pointCount == elevation.elevatedPointCount && elevatedEdges > 0 {
            elevation.ascent = RouteMetric(ascent, origin: .estimated)
            elevation.descent = RouteMetric(descent, origin: .estimated)
        }
        return elevation
    }

    private mutating func finishProfileSegment() {
        if !current.isEmpty { elevation.segments.append(current) }
        current.removeAll(keepingCapacity: true)
    }
}

enum RouteDistance {
    static func meters(from a: RouteCoordinate, to b: RouteCoordinate) -> Double {
        let radians = Double.pi / 180
        let latitude = (b.latitude - a.latitude) * radians
        let longitude = (b.longitude - a.longitude) * radians
        let haversine = pow(sin(latitude / 2), 2)
            + cos(a.latitude * radians) * cos(b.latitude * radians) * pow(sin(longitude / 2), 2)
        return 6_371_008.8 * 2 * asin(sqrt(min(1, max(0, haversine))))
    }
}
