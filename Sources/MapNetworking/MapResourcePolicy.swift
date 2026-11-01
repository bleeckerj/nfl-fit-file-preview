import Foundation

enum MapResourcePolicy {
    static let maximumBytes = 12 * 1024 * 1024
    static let maximumRequests = 128

    static func allows(_ url: URL) -> Bool {
        guard url.scheme == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443, url.fragment == nil,
              !url.pathComponents.contains(".."), !url.pathComponents.contains(".") else { return false }
        switch url.host {
        case "api.mapbox.com", "a.tiles.mapbox.com", "b.tiles.mapbox.com":
            return url.path == "/v4/mapbox.satellite.json" || url.path.hasPrefix("/v4/mapbox.satellite/")
        case "tiles.openfreemap.org":
            return url.path == "/planet" || url.path.hasPrefix("/planet/") || url.path.hasPrefix("/fonts/")
        case "tiles.mapterhorn.com":
            return url.path == "/tilejson.json" || url.path.hasSuffix(".webp") || url.path.hasSuffix(".png")
        default:
            return false
        }
    }
}
