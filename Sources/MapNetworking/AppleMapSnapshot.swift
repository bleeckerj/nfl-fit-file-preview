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
    let pitch: Int
    let heading: Double

    init(viewport: MKMapRect, size: CGSize, dark: Bool, pitch: Int = 0, heading: Double = 0) {
        x = viewport.minX
        y = viewport.minY
        width = viewport.width
        height = viewport.height
        let scale = min(1, Self.maximumDimension / max(size.width, size.height))
        self.size = CGSize(width: max(1, size.width * scale), height: max(1, size.height * scale))
        self.dark = dark
        self.pitch = pitch
        self.heading = heading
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
        guard let viewport, (0...60).contains(pitch), (0..<360).contains(heading) else { return nil }
        let options = MKMapSnapshotter.Options()
        options.size = size
        options.mapRect = viewport
        if pitch != 0 || heading != 0 {
            let flat = options.camera
            options.camera = MKMapCamera(lookingAtCenter: flat.centerCoordinate,
                fromDistance: flat.centerCoordinateDistance, pitch: CGFloat(pitch), heading: heading)
        }
        options.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        return MKMapSnapshotter(options: options)
    }
}

struct AppleMapSnapshot: Codable {
    let png: Data
    let projection: AppleMapProjection
}
