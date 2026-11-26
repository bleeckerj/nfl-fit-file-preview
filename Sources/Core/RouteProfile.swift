import Foundation

enum ProfileMetric: String, CaseIterable {
    case elevation = "Elevation"
    case power = "Power"
    case heartRate = "Heart Rate"
}

struct ProfileSample: Sendable {
    let coordinate: RouteCoordinate?
    let date: Date?
    let distance: Double?
    let elevation: Double?
    let power: Double?
    let heartRate: Double?
    let beginsSegment: Bool
    let beginsRouteSegment: Bool

    func value(for metric: ProfileMetric) -> Double? {
        switch metric {
        case .elevation: elevation
        case .power: power
        case .heartRate: heartRate
        }
    }
}

struct RouteProfileBuilder {
    private(set) var samples: [ProfileSample] = []
    private var previousCoordinate: RouteCoordinate?
    private var distance = 0.0
    private var beginsSegment = true

    mutating func append(_ coordinate: RouteCoordinate?, date: Date?, altitude: Double?,
                         power: Double? = nil, heartRate: Double? = nil) {
        if let previousCoordinate, let coordinate {
            distance += RouteDistance.meters(from: previousCoordinate, to: coordinate)
        }
        samples.append(ProfileSample(coordinate: coordinate, date: date,
            distance: coordinate == nil ? nil : distance,
            elevation: RouteMetric(altitude, allowsNegative: true)?.value,
            power: RouteMetric(power)?.value,
            heartRate: heartRate.flatMap { $0 > 0 ? RouteMetric($0)?.value : nil },
            beginsSegment: beginsSegment, beginsRouteSegment: previousCoordinate == nil))
        beginsSegment = false
        previousCoordinate = coordinate
    }

    mutating func split() {
        previousCoordinate = nil
        beginsSegment = true
    }
}
