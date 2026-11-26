import Foundation

struct MapLibreRoutePayload: Encodable {
    struct Placemark: Encodable {
        let name: String
        let position: [Double]
    }

    let segments: [[[Double]]]
    let bounds: [[Double]]
    let placemarks: [Placemark]

    init?(_ summary: RouteSummary, includingPlacemarks: Bool = true) {
        let extent = includingPlacemarks ? summary.mapBounds : RouteBounds(segments: summary.segments)
        guard let extent else { return nil }
        // Keep each point in the route's smallest longitude interval.
        func position(_ point: RouteCoordinate) -> [Double] {
            let delta = point.longitude - extent.centerLongitude
            return [point.longitude - (delta / 360).rounded() * 360, point.latitude]
        }
        segments = summary.segments.filter { !$0.isEmpty }.map { segment in
            segment.map(position)
        }
        placemarks = includingPlacemarks ? summary.placemarks.map { Placemark(name: $0.name, position: position($0.coordinate)) } : []
        let lat = min(85, max(-85, extent.centerLatitude))
        bounds = [[extent.centerLongitude - extent.longitudeSpan / 2, max(-85, lat - extent.latitudeSpan / 2)],
                  [extent.centerLongitude + extent.longitudeSpan / 2, min(85, lat + extent.latitudeSpan / 2)]]
    }
}
