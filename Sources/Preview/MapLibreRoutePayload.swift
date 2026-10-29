import Foundation

struct MapLibreRoutePayload: Encodable {
    let segments: [[[Double]]]
    let bounds: [[Double]]

    init?(_ summary: RouteSummary) {
        guard let extent = RouteBounds(segments: summary.segments) else { return nil }
        // Keep each point in the route's smallest longitude interval.
        segments = summary.segments.filter { !$0.isEmpty }.map { segment in
            segment.map { point in
                var longitude = point.longitude
                while longitude - extent.centerLongitude > 180 { longitude -= 360 }
                while longitude - extent.centerLongitude < -180 { longitude += 360 }
                return [longitude, point.latitude]
            }
        }
        let lat = min(85, max(-85, extent.centerLatitude))
        bounds = [[extent.centerLongitude - extent.longitudeSpan / 2, max(-85, lat - extent.latitudeSpan / 2)],
                  [extent.centerLongitude + extent.longitudeSpan / 2, min(85, lat + extent.latitudeSpan / 2)]]
    }
}
