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
            let size = request.maximumSize
            handler(QLThumbnailReply(contextSize: size, drawing: { context in
                outline.draw(in: context, size: size)
            }), nil)
        } catch { handler(nil, error) }
    }
}
