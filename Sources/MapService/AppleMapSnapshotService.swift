import AppKit
import MapKit
import OSLog

final class AppleMapSnapshotService {
    private struct Pending {
        let loader: MKMapSnapshotter
        let reply: (Data?) -> Void
    }

    private let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "AppleMaps")
    private var snapshots: [String: Pending] = [:]

    func start(_ data: Data, id: String, reply: @escaping (Data?) -> Void) {
        guard UUID(uuidString: id) != nil, snapshots[id] == nil, snapshots.count < 2, data.count <= 4096,
              let request = try? PropertyListDecoder().decode(AppleMapSnapshotRequest.self, from: data),
              let viewport = request.viewport else {
            reply(nil)
            return
        }
        let options = MKMapSnapshotter.Options()
        options.mapRect = viewport
        options.size = request.size
        options.appearance = NSAppearance(named: request.dark ? .darkAqua : .aqua)
        let loader = MKMapSnapshotter(options: options)
        snapshots[id] = Pending(loader: loader, reply: reply)
        loader.start(with: .main) { [weak self, weak loader] snapshot, error in
            guard let self, let loader, let pending = self.snapshots[id], pending.loader === loader else { return }
            self.snapshots.removeValue(forKey: id)
            guard let snapshot else {
                self.logger.error("MapKit snapshot failed with code \((error as NSError?)?.code ?? 0, privacy: .public)")
                pending.reply(nil)
                return
            }
            pending.reply(Self.encode(snapshot, viewport: viewport))
        }
    }

    func cancel(_ id: String) {
        guard let pending = snapshots.removeValue(forKey: id) else { return }
        pending.loader.cancel()
        pending.reply(nil)
    }

    func cancelAll() {
        for id in Array(snapshots.keys) { cancel(id) }
    }

    private static func encode(_ snapshot: MKMapSnapshotter.Snapshot, viewport: MKMapRect) -> Data? {
        let image = snapshot.image
        let bitmap = image.representations.compactMap { $0 as? NSBitmapImageRep }
            .max { $0.pixelsWide < $1.pixelsWide }
            ?? image.cgImage(forProposedRect: nil, context: nil, hints: nil).map { NSBitmapImageRep(cgImage: $0) }
        guard let png = bitmap?.representation(using: .png, properties: [:]) else { return nil }

        // Calibrate the flat Mercator projection with MapKit's actual image coordinates.
        let centerX = viewport.midX
        let centerY = viewport.midY
        let dx = centerX < MKMapSize.world.width / 2 ? viewport.width / 4 : -viewport.width / 4
        let dy = viewport.height / 4
        let sample = MKMapPoint(x: centerX + dx, y: centerY + dy)
        let center = snapshot.point(for: MKMapPoint(x: centerX, y: centerY).coordinate)
        let reference = snapshot.point(for: sample.coordinate)
        let projection = AppleMapProjection(
            center: CGPoint(x: center.x / image.size.width, y: center.y / image.size.height),
            scale: CGSize(width: (reference.x - center.x) / image.size.width / dx,
                          height: (reference.y - center.y) / image.size.height / dy))
        return try? PropertyListEncoder().encode(AppleMapSnapshot(png: png, projection: projection))
    }
}
