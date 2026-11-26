import Foundation

/// Measures only adjacent valid points within each GPX segment.
struct GPXSegmentAccumulator {
    var includesProfile = true
    private(set) var segments: [[RouteCoordinate]] = []
    private var current: [RouteCoordinate] = []
    private var previousDate: Date?
    private var completeTimes = true
    private var elapsed = 0.0
    private var timedEdges = 0
    private(set) var firstDate: Date?
    private(set) var pointCount = 0
    private(set) var distance = 0.0
    private(set) var elevations = RouteElevationAccumulator()
    private(set) var sensors = SensorAccumulator()
    private(set) var profile = RouteProfileBuilder()
    var names: [String] = []
    var descriptions: [String] = []
    var activityTypes: [String] = []

    var duration: Double? { completeTimes && timedEdges > 0 ? elapsed : nil }

    mutating func finishElevation() -> RouteElevation { elevations.finish() }

    mutating func append(_ coordinate: RouteCoordinate?, date: Date?, altitude: Double? = nil,
                         heartRate: Double? = nil, cadence: Double? = nil, temperature: Double? = nil,
                         power: Double? = nil) {
        guard let coordinate else { split(); return }
        if includesProfile {
            elevations.append(coordinate, altitude: altitude)
            profile.append(coordinate, date: date, altitude: altitude, power: power, heartRate: heartRate)
        }
        sensors.append(heartRate, for: .heartRate)
        sensors.append(power, for: .power)
        sensors.append(cadence, for: .cadence)
        sensors.append(temperature, for: .temperature)
        if firstDate == nil { firstDate = date }
        if let previous = current.last {
            distance += RouteDistance.meters(from: previous, to: coordinate)
            if let previousDate, let date, date >= previousDate {
                elapsed += date.timeIntervalSince(previousDate)
                timedEdges += 1
            } else {
                completeTimes = false
            }
        }
        if date == nil { completeTimes = false }
        previousDate = date
        current.append(coordinate)
        pointCount += 1
    }

    mutating func split() {
        elevations.split()
        profile.split()
        if !current.isEmpty { segments.append(current) }
        current.removeAll(keepingCapacity: true)
        previousDate = nil
    }

}
