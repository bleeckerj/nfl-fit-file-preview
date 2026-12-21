import CoreGraphics
import Foundation

struct RouteThumbnailOutline {
    private let path: CGPath
    private let bounds: CGRect

    init?(segments: [[RouteCoordinate]]) {
        let lines = segments.filter { $0.count > 1 }
        guard let extent = RouteBounds(segments: lines) else { return nil }
        let longitudeScale = max(0.01, cos(extent.centerLatitude * .pi / 180))
        let path = CGMutablePath()
        for line in lines {
            for (index, coordinate) in line.enumerated() {
                let delta = coordinate.longitude - extent.centerLongitude
                let longitude = delta - (delta / 360).rounded() * 360
                let point = CGPoint(x: longitude * longitudeScale, y: coordinate.latitude - extent.centerLatitude)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
        let bounds = path.boundingBoxOfPath
        guard !bounds.isNull, max(bounds.width, bounds.height) > 0 else { return nil }
        self.path = path
        self.bounds = bounds
    }

    func draw(in context: CGContext) -> Bool {
        // Quick Look requests points and supplies a bitmap at the display scale.
        let pixels = CGRect(x: 0, y: 0, width: context.width, height: context.height)
        let rect = context.convertToUserSpace(pixels)
        let side = min(rect.width, rect.height)
        guard side.isFinite, side > 0 else { return false }
        context.setFillColor(red: 0.06, green: 0.12, blue: 0.20, alpha: 1)
        // Finder masks the completed thumbnail. Transparent corners expose its white backing.
        context.fill(rect)
        let scale = side * 0.80 / max(bounds.width, bounds.height)
        var transform = CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .scaledBy(x: scale, y: scale).translatedBy(x: -bounds.midX, y: -bounds.midY)
        guard let fitted = path.copy(using: &transform) else { return false }
        context.setLineCap(.round)
        context.setLineJoin(.round)
        // Keep nearby return legs distinct, with a one-point floor for small Finder icons.
        context.setLineWidth(max(1, side * 0.009))
        context.setStrokeColor(red: 0.35, green: 0.88, blue: 0.93, alpha: 1)
        context.addPath(fitted)
        context.strokePath()
        return true
    }
}
