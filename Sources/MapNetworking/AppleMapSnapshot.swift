import MapKit

struct AppleMapSnapshotRequest: Codable {
    private let x: Double
    private let y: Double
    private let width: Double
    private let height: Double
    let size: CGSize
    let dark: Bool

    init(viewport: MKMapRect, size: CGSize, dark: Bool) {
        x = viewport.minX
        y = viewport.minY
        width = viewport.width
        height = viewport.height
        let scale = min(1, 1600 / max(size.width, size.height))
        self.size = CGSize(width: max(1, size.width * scale), height: max(1, size.height * scale))
        self.dark = dark
    }

    var viewport: MKMapRect? {
        let world = MKMapSize.world.width
        guard (-world / 2...world).contains(x), (0...world).contains(y),
              width > 0, width <= world, height > 0, height <= world,
              (1...1600).contains(size.width), (1...1600).contains(size.height) else { return nil }
        return MKMapRect(x: x, y: y, width: width, height: height)
    }
}

struct AppleMapSnapshot: Codable {
    let png: Data
    let projection: AppleMapProjection
}

struct AppleMapProjection: Codable {
    let center: CGPoint
    let scale: CGSize

    func point(for coordinate: CLLocationCoordinate2D, viewport: MKMapRect) -> CGPoint {
        let point = MKMapPoint(coordinate)
        let world = MKMapSize.world.width
        let offsetX = point.x - viewport.midX
        let wrappedX = offsetX - (offsetX / world).rounded() * world
        return CGPoint(x: center.x + wrappedX * scale.width,
                       y: center.y + (point.y - viewport.midY) * scale.height)
    }

    static func fitted(to viewport: MKMapRect) -> AppleMapProjection {
        AppleMapProjection(center: CGPoint(x: 0.5, y: 0.5),
                           scale: CGSize(width: 1 / viewport.width, height: -1 / viewport.height))
    }
}
