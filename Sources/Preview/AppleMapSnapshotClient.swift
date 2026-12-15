import AppKit
import MapKit

struct AppleMapImage {
    let image: NSImage
    let projection: AppleMapProjection
}

protocol AppleMapSnapshotLoading: AnyObject {
    func load(_ request: AppleMapSnapshotRequest, completion: @escaping (AppleMapImage?) -> Void)
    func cancel()
}

/// The app can display MapKit's image directly, without a PNG round trip on the main thread.
final class LocalAppleMapSnapshotClient: AppleMapSnapshotLoading {
    private var active: MKMapSnapshotter?

    func load(_ request: AppleMapSnapshotRequest, completion: @escaping (AppleMapImage?) -> Void) {
        cancel()
        guard let viewport = request.viewport, let loader = request.snapshotter() else {
            completion(nil)
            return
        }
        active = loader
        loader.start(with: .main) { [weak self, weak loader] snapshot, _ in
            guard let self, let loader, self.active === loader else { return }
            self.active = nil
            completion(snapshot.map { AppleMapImage(image: $0.image, projection: .calibrated($0, viewport: viewport)) })
        }
    }

    func cancel() {
        let loader = active
        active = nil
        loader?.cancel()
    }

    deinit { cancel() }
}

#if FIT_APP
typealias AppleMapSnapshotClient = LocalAppleMapSnapshotClient
#else
final class AppleMapSnapshotClient: AppleMapSnapshotLoading {
    private var connection: MapResourceConnection?
    private var activeID: String?

    func load(_ request: AppleMapSnapshotRequest, completion: @escaping (AppleMapImage?) -> Void) {
        let id = UUID().uuidString
        let receive: (Data?) -> Void = { [weak self] data in
            DispatchQueue.main.async {
                guard let self, self.activeID == id else { return }
                self.activeID = nil
                guard let data, let snapshot = try? PropertyListDecoder().decode(AppleMapSnapshot.self, from: data),
                      let image = NSImage(data: snapshot.png) else {
                    completion(nil)
                    return
                }
                completion(AppleMapImage(image: image, projection: snapshot.projection))
            }
        }
        activeID = id
        if connection == nil {
            connection = MapResourceConnection.connect(from: Bundle(for: RouteMapView.self))
        }
        guard let data = try? PropertyListEncoder().encode(request),
              let proxy = connection?.remoteObjectProxyWithErrorHandler({ _ in receive(nil) }) as? MapResourceProtocol else {
            receive(nil)
            return
        }
        proxy.snapshot(data, requestID: id, reply: receive)
    }

    func cancel() {
        guard let id = activeID else { return }
        activeID = nil
        (connection?.remoteObjectProxy as? MapResourceProtocol)?.cancelSnapshot(id)
    }

    deinit { cancel(); connection?.invalidate() }
}
#endif
