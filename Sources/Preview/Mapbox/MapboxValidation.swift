import Foundation
import ImageIO

enum MapboxCheck: String, Codable {
    case verified, invalid, forbidden, rateLimited, offline, unavailable

    var denied: Bool { self == .invalid || self == .forbidden }

    var message: String {
        switch self {
        case .verified: return "Satellite imagery verified."
        case .invalid: return "Mapbox rejected this token. Check it or create a new public token."
        case .forbidden: return "Access denied. Check account access, permissions and website restrictions."
        case .rateLimited: return "Mapbox’s request limit was reached. Try again later."
        case .offline: return "Offline. Reconnect and try again."
        case .unavailable: return "Couldn’t verify satellite imagery. Try again later."
        }
    }

    static func response(data: Data?, status: Int, code: Int) -> Self {
        switch status {
        case 401: return .invalid
        case 403: return .forbidden
        case 429: return .rateLimited
        case 200 where code == 0:
            guard let data, let source = CGImageSourceCreateWithData(data as CFData, nil),
                  CGImageSourceGetStatus(source) == .statusComplete,
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
                  image.width == 512, image.height == 512 else { return .unavailable }
            return .verified
        default:
            return code == NSURLErrorNotConnectedToInternet || code == NSURLErrorNetworkConnectionLost
                ? .offline : .unavailable
        }
    }
}
