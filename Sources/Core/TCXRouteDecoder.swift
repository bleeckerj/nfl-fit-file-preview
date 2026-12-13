import Foundation

enum TCXRouteDecoder {
    static func decode(url: URL, includesProfile: Bool) throws -> RouteSummary {
        try decode(data: LocalRouteXML.read(url, format: "TCX"), filename: url.lastPathComponent,
                   includesProfile: includesProfile)
    }

    static func decode(data: Data, filename: String, includesProfile: Bool = true) throws -> RouteSummary {
        let reader = TCXReader(includesProfile: includesProfile)
        try LocalRouteXML(start: reader.start, end: reader.end)
            .parse(data, format: "TCX", allowIndentedDeclaration: true)
        guard reader.validRoot else { throw RouteXMLFileError.malformed("TCX") }
        guard var activity = reader.selected else { throw RouteXMLFileError.empty("TCX") }
        return activity.summary(filename: filename, activityCount: reader.activityCount)
    }
}

private struct TCXPoint {
    var date: Date?
    var latitude: Double?
    var longitude: Double?
    var altitude: Double?
    var heartRate: Double?
    var cadence: Double?
    var power: Double?
}

private struct TCXActivity {
    var sport: String?
    var activityDate: Date?
    private var firstSample: Date?
    private var lastSample: Date?
    private var previousCoordinate: RouteCoordinate?
    private var distance = 0.0
    private var geometry = RouteSegmentBuilder()
    private var elevations = RouteElevationAccumulator()
    private var profile = RouteProfileBuilder()
    private var sensors = SensorAccumulator()
    private(set) var isPreviewable = false

    mutating func append(_ point: TCXPoint, includesProfile: Bool) {
        let coordinate = point.latitude.flatMap { latitude in point.longitude.flatMap {
            RouteCoordinate(latitude: latitude, longitude: $0)
        } }
        geometry.append(coordinate)
        if let previousCoordinate, let coordinate { distance += RouteDistance.meters(from: previousCoordinate, to: coordinate) }
        previousCoordinate = coordinate
        isPreviewable = isPreviewable || coordinate != nil || (point.date != nil &&
            (point.altitude != nil || point.heartRate != nil || point.power != nil))
        guard includesProfile else { return }
        if let date = point.date {
            firstSample = firstSample ?? date
            lastSample = max(lastSample ?? date, date)
        }
        elevations.append(coordinate, altitude: point.altitude)
        profile.append(coordinate, date: point.date, altitude: point.altitude,
                       power: point.power, heartRate: point.heartRate)
        sensors.append(point.power, for: .power)
        sensors.append(point.heartRate, for: .heartRate)
        sensors.append(point.cadence, for: .cadence)
    }

    mutating func split() {
        geometry.split()
        elevations.split()
        profile.split()
        previousCoordinate = nil
    }

    mutating func summary(filename: String, activityCount: Int) -> RouteSummary {
        split()
        let date = activityDate ?? firstSample
        let elapsed = firstSample.flatMap { first in lastSample?.timeIntervalSince(first) }
        let metadata = RouteMetadata(activityCount: activityCount, activityTypes: sport.map { [$0] } ?? [],
            elevation: elevations.finish(), sensors: sensors.statistics)
        return RouteSummary(filename: filename, segments: geometry.finish(), date: date,
            distanceMeters: distance > 0 ? distance : nil, durationSeconds: elapsed,
            durationIsElapsed: true, distanceIsEstimated: true, metadata: metadata, profile: profile.samples)
    }
}

private final class TCXReader {
    private static let namespace = "http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2"
    private static let extensionNamespace = "http://www.garmin.com/xmlschemas/ActivityExtension/v2"
    private static let activity = ["TrainingCenterDatabase", "Activities", "Activity"]
    private static let track = activity + ["Lap", "Track"]
    private static let trackpoint = track + ["Trackpoint"]
    private let includesProfile: Bool
    private let timestamps = ISO8601DateFormatter()
    private let fractionalTimestamps: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private var current = TCXActivity()
    private var point = TCXPoint()
    private(set) var validRoot = false
    private(set) var selected: TCXActivity?
    private(set) var activityCount = 0

    init(includesProfile: Bool) { self.includesProfile = includesProfile }

    func start(_ path: [RouteXMLElement], attributes: [String: String]) -> Int? {
        let names = path.map { $0.namespace == Self.namespace ? $0.name : "" }
        if names.count == 1 { validRoot = names == ["TrainingCenterDatabase"] }
        guard validRoot else { return nil }
        if names == Self.activity {
            activityCount += 1
            current = TCXActivity()
            current.sport = MetadataText.clean(attributes["Sport"])
        }
        guard selected == nil else { return nil }
        if names == Self.trackpoint { point = TCXPoint() }
        return field(path, names: names) == nil ? nil : 256
    }

    func end(_ path: [RouteXMLElement], text: String?) {
        guard selected == nil, validRoot else { return }
        let names = path.map { $0.namespace == Self.namespace ? $0.name : "" }
        if names == Self.trackpoint { current.append(point, includesProfile: includesProfile); return }
        if names == Self.track { current.split(); return }
        if names == Self.activity {
            if current.isPreviewable { selected = current }
            return
        }
        guard let text, let field = field(path, names: names) else { return }
        let value = Double(text).flatMap { $0.isFinite ? $0 : nil }
        switch field {
        case "Id": current.activityDate = date(text)
        case "Time": point.date = date(text)
        case "LatitudeDegrees": point.latitude = value
        case "LongitudeDegrees": point.longitude = value
        case "AltitudeMeters": point.altitude = value
        case "Cadence": point.cadence = RouteMetric(value)?.value
        case "Value": point.heartRate = value.flatMap { $0 > 0 ? $0 : nil }
        case "Watts": point.power = RouteMetric(value)?.value
        default: break
        }
    }

    private func field(_ path: [RouteXMLElement], names: [String]) -> String? {
        if names == Self.activity + ["Id"] { return "Id" }
        let suffix = Array(names.dropFirst(Self.trackpoint.count))
        guard names.starts(with: Self.trackpoint), let leaf = suffix.last else { return nil }
        if suffix.count == 1, ["Time", "AltitudeMeters", "Cadence"].contains(leaf) { return leaf }
        if suffix == ["HeartRateBpm", "Value"] { return "Value" }
        if suffix == ["Position", "LatitudeDegrees"] || suffix == ["Position", "LongitudeDegrees"] { return leaf }
        if suffix == ["Extensions", "", ""],
           path.suffix(2).map(\.namespace).allSatisfy({ $0 == Self.extensionNamespace }),
           path.suffix(2).map(\.name) == ["TPX", "Watts"] { return "Watts" }
        return nil
    }

    private func date(_ text: String) -> Date? {
        fractionalTimestamps.date(from: text) ?? timestamps.date(from: text)
    }
}
