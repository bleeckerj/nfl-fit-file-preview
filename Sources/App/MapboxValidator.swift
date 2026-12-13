import Foundation

enum MapboxValidator {
    static func test(_ token: String) async -> MapboxCheck {
        guard let url = MapboxRequest.authorize(MapboxRequest.sample, token: token) else { return .invalid }
        return await withCheckedContinuation { continuation in
            let download = MapResourceDownload(url: url) { bytes, status, code in
                continuation.resume(returning: MapboxCheck.response(data: bytes, status: status, code: code))
            }
            download.start()
        }
    }
}
