import AppKit

struct AppleMapImage {
    let image: NSImage
    let projection: AppleMapProjection
}

final class AppleMapSnapshotClient {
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
