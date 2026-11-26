import Foundation

enum RouteFileDecoder {
    static func decode(url: URL, includesProfile: Bool = true) throws -> RouteSummary {
        switch url.pathExtension.lowercased() {
        case "gpx": return try GPXRouteDecoder.decode(url: url, includesProfile: includesProfile)
        default: return try FITRouteDecoder.decode(url: url, includesProfile: includesProfile)
        }
    }
}
