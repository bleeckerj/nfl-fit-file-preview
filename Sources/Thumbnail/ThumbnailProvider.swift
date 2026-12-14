import CoreGraphics
import Foundation
import QuickLookThumbnailing

final class ThumbnailProvider: QLThumbnailProvider {
    override func provideThumbnail(for request: QLFileThumbnailRequest,
                                   _ handler: @escaping (QLThumbnailReply?, (any Error)?) -> Void) {
        do {
            let route = try RouteFileDecoder.decode(url: request.fileURL, includesProfile: false)
            guard let outline = RouteThumbnailOutline(segments: route.segments) else {
                handler(nil, CocoaError(.featureUnsupported))
                return
            }
            handler(QLThumbnailReply(contextSize: request.maximumSize, drawing: { context in
                outline.draw(in: context)
            }), nil)
        } catch { handler(nil, error) }
    }
}
