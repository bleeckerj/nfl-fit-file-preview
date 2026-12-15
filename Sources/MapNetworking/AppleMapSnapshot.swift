import AppKit
import MapKit

struct AppleMapSnapshotRequest: Codable {
    static let maximumDimension: CGFloat = 1600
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
        let scale = min(1, Self.maximumDimension / max(size.width, size.height))
        self.size = CGSize(width: max(1, size.width * scale), height: max(1, size.height * scale))
        self.dark = dark
    }

    var viewport: MKMapRect? {
        let world = MKMapSize.world.width
        guard (-world / 2...world).contains(x), (0...world).contains(y),
              width > 0, width <= world, height > 0, height <= world,
              (1...Self.maximumDimension).contains(size.width),
              (1...Self.maximumDimension).contains(size.height) else { return nil }
        return MKMapRect(x: x, y: y, width: width, height: height)
    }

    func snapshotter() -> MKMapSnapshotter? {
        guard let viewport else { return nil }
        let options = MKMapSnapshotter.Options()
        options.mapRect = viewport
        options.size = size
        options.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        return MKMapSnapshotter(options: options)
    }
}

struct AppleMapSnapshot: Codable {
    let png: Data
    let projection: AppleMapProjection
}

struct AppleMapProjection: Codable {
    let center: CGPoint
    let scale: CGSize

    // Calibrate the flat Mercator projection with MapKit's actual image coordinates.
    static func calibrated(_ snapshot: MKMapSnapshotter.Snapshot, viewport: MKMapRect) -> Self {
        let size = snapshot.image.size
        let centerX = viewport.midX
        let centerY = viewport.midY
        let dx = centerX < MKMapSize.world.width / 2 ? viewport.width / 4 : -viewport.width / 4
        let dy = viewport.height / 4
        let sample = MKMapPoint(x: centerX + dx, y: centerY + dy)
        let center = snapshot.point(for: MKMapPoint(x: centerX, y: centerY).coordinate)
        let reference = snapshot.point(for: sample.coordinate)
        return AppleMapProjection(
            center: CGPoint(x: center.x / size.width, y: center.y / size.height),
            scale: CGSize(width: (reference.x - center.x) / size.width / dx,
                          height: (reference.y - center.y) / size.height / dy))
    }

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
