import MapKit

/// A planar perspective projection in normalized image coordinates. The helper
/// sends this instead of sending the user's route to the snapshot renderer.
struct AppleMapProjection: Codable {
    let center: CGPoint
    let scale: CGSize
    var cross = CGSize.zero
    var depth = CGPoint.zero

    static func calibrated(_ snapshot: MKMapSnapshotter.Snapshot, viewport: MKMapRect) -> Self {
        let size = snapshot.image.size
        return calibrated(viewport: viewport) { point in
            let location = snapshot.point(for: point.coordinate)
            return CGPoint(x: location.x / size.width, y: location.y / size.height)
        }
    }

    static func calibrated(viewport: MKMapRect, sample: (MKMapPoint) -> CGPoint) -> Self {
        let center = sample(MKMapPoint(x: viewport.midX, y: viewport.midY))
        let step = min(viewport.width, viewport.height) / 8
        // Opposite samples give the slope and perspective denominator for each axis.
        func axis(_ dx: Double, _ dy: Double) -> (x: Double, y: Double, depth: Double) {
            let plus = sample(MKMapPoint(x: viewport.midX + dx, y: viewport.midY + dy))
            let minus = sample(MKMapPoint(x: viewport.midX - dx, y: viewport.midY - dy))
            let a = hypot(plus.x - center.x, plus.y - center.y)
            let b = hypot(minus.x - center.x, minus.y - center.y)
            let ratio = (b - a) / (a + b)
            let factor = (1 - ratio * ratio) / (2 * step)
            return ((plus.x - minus.x) * factor, (plus.y - minus.y) * factor, ratio / step)
        }
        let x = axis(step, 0), y = axis(0, step)
        guard x.depth.isFinite, y.depth.isFinite else { return fitted(to: viewport) }
        return Self(center: center, scale: CGSize(width: x.x, height: y.y),
                    cross: CGSize(width: y.x, height: x.y), depth: CGPoint(x: x.depth, y: y.depth))
    }

    func point(for coordinate: CLLocationCoordinate2D, viewport: MKMapRect) -> CGPoint? {
        let offset = offset(of: MKMapPoint(coordinate), from: viewport)
        let denominator = 1 + offset.x * depth.x + offset.y * depth.y
        guard denominator > 0.0001 else { return nil }
        let delta = displacement(offset)
        return CGPoint(x: center.x + delta.x / denominator, y: center.y + delta.y / denominator)
    }

    func offset(of point: MKMapPoint, from viewport: MKMapRect) -> CGPoint {
        let world = MKMapSize.world.width
        let dx = point.x - viewport.midX
        return CGPoint(x: dx - (dx / world).rounded() * world, y: point.y - viewport.midY)
    }

    // While dragging, translate the entire cached image and overlay together.
    func displacement(_ offset: CGPoint) -> CGPoint {
        CGPoint(x: scale.width * offset.x + cross.width * offset.y,
                y: cross.height * offset.x + scale.height * offset.y)
    }

    func mapDelta(_ movement: CGPoint) -> CGPoint {
        let det = scale.width * scale.height - cross.width * cross.height
        guard det.isFinite, det != 0 else { return .zero }
        return CGPoint(x: (scale.height * movement.x - cross.width * movement.y) / det,
                       y: (scale.width * movement.y - cross.height * movement.x) / det)
    }

    static func fitted(to viewport: MKMapRect) -> AppleMapProjection {
        AppleMapProjection(center: CGPoint(x: 0.5, y: 0.5),
                           scale: CGSize(width: 1 / viewport.width, height: -1 / viewport.height))
    }
}
