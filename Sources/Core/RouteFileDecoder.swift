import Foundation

enum RouteFileDecoder {
    static func decode(url: URL, includesProfile: Bool = true) throws -> RouteSummary {
        switch url.pathExtension.lowercased() {
        case "gpx": return try GPXRouteDecoder.decode(url: url, includesProfile: includesProfile)
        case "tcx": return try TCXRouteDecoder.decode(url: url, includesProfile: includesProfile)
        case "kml": return try KMLRouteDecoder.decode(url: url)
        default: return try FITRouteDecoder.decode(url: url, includesProfile: includesProfile)
        }
    }
}
