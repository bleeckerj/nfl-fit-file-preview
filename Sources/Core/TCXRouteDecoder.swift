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
        guard var route = reader.activity ?? reader.course else { throw RouteXMLFileError.empty("TCX") }
        return route.summary(filename: filename, activityCount: reader.activity == nil ? nil : reader.activityCount)
    }
}

private struct TCXPoint {
    var name: String?
    var date: Date?
    var latitude: Double?
    var longitude: Double?
    var altitude: Double?
    var heartRate: Double?
    var cadence: Double?
    var power: Double?

    var coordinate: RouteCoordinate? {
        guard let latitude, let longitude else { return nil }
        return RouteCoordinate(latitude: latitude, longitude: longitude)
    }
}

private struct TCXRoute {
    var name: String?
    var placemarks: [RoutePlacemark] = []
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
    var hasCourseLine: Bool { geometry.segments.contains { $0.count > 1 } }

    mutating func append(_ point: TCXPoint, includesProfile: Bool) {
        let coordinate = point.coordinate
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

    mutating func summary(filename: String, activityCount: Int?) -> RouteSummary {
        split()
        let date = activityDate ?? firstSample
        let elapsed = firstSample.flatMap { first in lastSample?.timeIntervalSince(first) }
        let metadata = RouteMetadata(activityCount: activityCount, name: name, activityTypes: sport.map { [$0] } ?? [],
            elevation: elevations.finish(), sensors: sensors.statistics)
        return RouteSummary(filename: filename, segments: geometry.finish(), date: date,
            distanceMeters: distance > 0 ? distance : nil, durationSeconds: elapsed,
            durationIsElapsed: true, distanceIsEstimated: true, metadata: metadata, profile: profile.samples,
            placemarks: placemarks)
    }
}

private final class TCXReader {
    private static let namespace = "http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2"
    private static let extensionNamespace = "http://www.garmin.com/xmlschemas/ActivityExtension/v2"
    private static let activityPath = ["TrainingCenterDatabase", "Activities", "Activity"]
    private static let coursePath = ["TrainingCenterDatabase", "Courses", "Course"]
    private static let cuePath = coursePath + ["CoursePoint"]
    private static let courseName = coursePath + ["Name"]
    private static let cueName = cuePath + ["Name"]
    private static let activityID = activityPath + ["Id"]
    private static let activityTrack = activityPath + ["Lap", "Track"]
    private static let courseTrack = coursePath + ["Track"]
    private static let activityPoint = activityTrack + ["Trackpoint"]
    private static let coursePoint = courseTrack + ["Trackpoint"]
    private static let pointPaths = [activityPoint, coursePoint, cuePath]
    private let includesProfile: Bool
    private let timestamps = ISO8601DateFormatter()
    private let fractionalTimestamps: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private var current = TCXRoute()
    private var point = TCXPoint()
    private(set) var validRoot = false
    private(set) var activity: TCXRoute?
    private(set) var course: TCXRoute?
    private(set) var activityCount = 0

    init(includesProfile: Bool) { self.includesProfile = includesProfile }

    private func shouldRead(_ names: [String]) -> Bool {
        guard validRoot, activity == nil else { return false }
        if course != nil && names.starts(with: Self.coursePath) { return false }
        return includesProfile || !names.starts(with: Self.cuePath)
    }

    func start(_ path: [RouteXMLElement], attributes: [String: String]) -> Int? {
        let names = path.map { $0.namespace == Self.namespace ? $0.name : "" }
        if names.count == 1 { validRoot = names == ["TrainingCenterDatabase"] }
        guard validRoot else { return nil }
        if names == Self.activityPath { activityCount += 1 }
        guard shouldRead(names) else { return nil }
        if names == Self.activityPath || names == Self.coursePath {
            current = TCXRoute()
            if names == Self.activityPath { current.sport = MetadataText.clean(attributes["Sport"]) }
        }
        if Self.pointPaths.contains(names) { point = TCXPoint() }
        if names == Self.courseName || names == Self.cueName { return 16_384 }
        return field(path, names: names) == nil ? nil : 256
    }

    func end(_ path: [RouteXMLElement], text: String?) {
        let names = path.map { $0.namespace == Self.namespace ? $0.name : "" }
        guard shouldRead(names) else { return }
        if names == Self.activityPoint || names == Self.coursePoint {
            current.append(point, includesProfile: includesProfile)
            return
        }
        if names == Self.activityTrack || names == Self.courseTrack { current.split(); return }
        if names == Self.activityPath {
            if current.isPreviewable { activity = current }
            return
        }
        if names == Self.coursePath {
            if current.hasCourseLine { course = current }
            return
        }
        if names == Self.courseName { current.name = MetadataText.clean(text); return }
        if names == Self.cueName { point.name = MetadataText.clean(text); return }
        if names == Self.cuePath {
            if let name = point.name, let coordinate = point.coordinate {
                current.placemarks.append(RoutePlacemark(name: name, coordinate: coordinate))
            }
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
        if names == Self.activityID { return "Id" }
        guard let prefix = Self.pointPaths.first(where: { names.starts(with: $0) }),
              let leaf = names.last else { return nil }
        let suffix = Array(names.dropFirst(prefix.count))
        if suffix == ["Position", "LatitudeDegrees"] || suffix == ["Position", "LongitudeDegrees"] { return leaf }
        guard prefix != Self.cuePath else { return nil }
        if suffix.count == 1, ["Time", "AltitudeMeters", "Cadence"].contains(leaf) { return leaf }
        if suffix == ["HeartRateBpm", "Value"] { return "Value" }
        if suffix == ["Extensions", "", ""],
           path.suffix(2).map(\.namespace).allSatisfy({ $0 == Self.extensionNamespace }),
           path.suffix(2).map(\.name) == ["TPX", "Watts"] { return "Watts" }
        return nil
    }

    private func date(_ text: String) -> Date? {
        fractionalTimestamps.date(from: text) ?? timestamps.date(from: text)
    }
}
