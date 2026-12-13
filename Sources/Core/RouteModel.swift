import Foundation

struct RouteCoordinate: Equatable, Sendable {
    let latitude: Double
    let longitude: Double

    init?(latitude: Double, longitude: Double) {
        guard latitude.isFinite, longitude.isFinite,
              (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        self.latitude = latitude
        self.longitude = longitude
    }
}

struct RoutePlacemark: Sendable {
    let name: String
    let coordinate: RouteCoordinate
}

struct RouteSummary: Sendable {
    let filename: String
    let segments: [[RouteCoordinate]]
    let date: Date?
    let distanceMeters: Double?
    let durationSeconds: Double?
    let durationIsElapsed: Bool
    var sessionElapsedSeconds: Double?
    var elapsedSeconds: Double? { durationIsElapsed ? durationSeconds : sessionElapsedSeconds }
    var distanceIsEstimated = false
    var metadata = RouteMetadata()
    var profile: [ProfileSample] = []
    var placemarks: [RoutePlacemark] = []

    var start: RouteCoordinate? { segments.first?.first }
    var end: RouteCoordinate? { segments.last?.last }
    var pointCount: Int { segments.reduce(0) { $0 + $1.count } }
    var hasMapContent: Bool { start != nil || !placemarks.isEmpty }
    var hasRouteLine: Bool { segments.contains { $0.count > 1 } }
    var mapBounds: RouteBounds? {
        RouteBounds(segments: segments + [placemarks.map(\.coordinate)])
    }

    var calculatedAverageSpeed: RouteMetric? {
        guard metadata.sessions.isEmpty,
              metadata.sensors.first(where: { $0.kind == .speed })?.average?.origin != .file,
              let distanceMeters, let durationSeconds, durationSeconds > 0 else { return nil }
        return RouteMetric(distanceMeters / durationSeconds, origin: .estimated)
    }
}

enum FITPreviewError: LocalizedError {
    case unreadable
    case malformed
    case tooLarge

    var errorDescription: String? {
        switch self {
        case .unreadable: return "This FIT file could not be read."
        case .malformed: return "This file is incomplete or is not a valid FIT recording."
        case .tooLarge: return "This FIT file is too large to preview. The limit is 100 MB."
        }
    }
}
