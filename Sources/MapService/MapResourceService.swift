import Foundation
import OSLog

final class MapResourceService: NSObject, MapResourceProtocol {
    func openFileAccessSettings(reply: @escaping (Bool) -> Void) {
        DispatchQueue.main.async { RouteOpener.openFileAccessSettings(reply: reply) }
    }

    func openRoute(_ bookmark: Data, reply: @escaping (Bool) -> Void) {
        DispatchQueue.main.async { RouteOpener.open(bookmark, reply: reply) }
    }

    private var downloads: [String: MapResourceDownload] = [:]
    private let snapshots = AppleMapSnapshotService()

    func snapshot(_ request: Data, requestID: String, reply: @escaping (Data?) -> Void) {
        DispatchQueue.main.async { self.snapshots.start(request, id: requestID, reply: reply) }
    }

    func cancelSnapshot(_ requestID: String) {
        DispatchQueue.main.async { self.snapshots.cancel(requestID) }
    }

    func fetch(_ address: String, requestID: String, reply: @escaping (Data?, Int, Int) -> Void) {
        DispatchQueue.main.async {
            self.startDownload(address, requestID: requestID, reply: reply)
        }
    }

    private func startDownload(_ address: String, requestID: String, reply: @escaping (Data?, Int, Int) -> Void) {
        guard UUID(uuidString: requestID) != nil, downloads[requestID] == nil,
              downloads.count < MapResourcePolicy.maximumRequests,
              address.utf8.count < 8192, let url = URL(string: address), MapResourcePolicy.allows(url) else {
            reply(nil, 0, NSURLErrorUnsupportedURL)
            return
        }
        let download = MapResourceDownload(url: url) { [weak self] data, status, code in
            DispatchQueue.main.async {
                self?.downloads.removeValue(forKey: requestID)
                reply(data, status, code)
            }
        }
        downloads[requestID] = download
        download.start()
    }

    func cancel(_ requestID: String) {
        DispatchQueue.main.async { self.downloads[requestID]?.cancel() }
    }

    func cancelAll() {
        DispatchQueue.main.async {
            self.downloads.values.forEach { $0.cancel() }
            self.snapshots.cancelAll()
        }
    }
}

#if !FIT_APP
private final class MapResourceServiceDelegate: NSObject, NSXPCListenerDelegate {
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        guard connection.effectiveUserIdentifier == geteuid(),
              let requirement = MapResourceSigning.parentRequirement(service: .main) else {
            Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "MapResources").error("Map helper could not establish its parent signing requirement")
            return false
        }
        connection.setCodeSigningRequirement(requirement)
        connection.exportedInterface = NSXPCInterface(with: MapResourceProtocol.self)
        let service = MapResourceService()
        connection.exportedObject = service
        connection.invalidationHandler = { service.cancelAll() }
        connection.resume()
        return true
    }
}

@main
struct MapResourceServiceMain {
    static func main() {
        let delegate = MapResourceServiceDelegate()
        let listener = NSXPCListener.service()
        listener.delegate = delegate
        listener.resume()
        dispatchMain()
    }
}
#endif
