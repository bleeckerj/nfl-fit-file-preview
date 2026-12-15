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
              let viewport = request.viewport, let loader = request.snapshotter() else {
            reply(nil)
            return
        }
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

        let projection = AppleMapProjection.calibrated(snapshot, viewport: viewport)
        return try? PropertyListEncoder().encode(AppleMapSnapshot(png: png, projection: projection))
    }
}
