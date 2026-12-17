import Foundation
import OSLog

@objc(FITMapResourceProtocol)
protocol MapResourceProtocol {
    func openRoute(_ bookmark: Data, reply: @escaping (Bool) -> Void)
    func openFileAccessSettings(reply: @escaping (Bool) -> Void)
    func fetch(_ address: String, requestID: String, reply: @escaping (Data?, Int, Int) -> Void)
    func cancel(_ requestID: String)
    func snapshot(_ request: Data, requestID: String, reply: @escaping (Data?) -> Void)
    func cancelSnapshot(_ requestID: String)
}

final class MapResourceConnection {
    static let fileAccessLink = URL(string: "fitpreview://settings/files-and-folders")!

    static func openFileAccessSettings(completion: @escaping (Bool) -> Void) {
        requestHostAction(completion: completion) { service, finish in
            service.openFileAccessSettings(reply: finish)
        }
    }

    static func openRoute(_ file: URL, completion: @escaping (Bool) -> Void) {
        let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "RouteOpen")
        guard file.isFileURL else { completion(false); return }
        let bookmark: Data
        do { bookmark = try file.bookmarkData() }
        catch {
            logger.error("Bookmark creation failed: \((error as NSError).code, privacy: .public)")
            completion(false); return
        }
        requestHostAction(completion: completion) { service, finish in
            service.openRoute(bookmark, reply: finish)
        }
    }

    private static func requestHostAction(completion: @escaping (Bool) -> Void,
                                          send: (MapResourceProtocol, @escaping (Bool) -> Void) -> Void) {
        guard let connection = connect(from: .main) else { completion(false); return }
        let finish: (Bool) -> Void = { success in
            connection.invalidate()
            DispatchQueue.main.async { completion(success) }
        }
        guard let proxy = connection.remoteObjectProxyWithErrorHandler({ _ in finish(false) })
            as? MapResourceProtocol else { finish(false); return }
        send(proxy, finish)
    }

    #if FIT_APP
    private let service = MapResourceService()
    static func connect(from bundle: Bundle) -> MapResourceConnection? { MapResourceConnection() }
    var remoteObjectProxy: Any { service }
    func remoteObjectProxyWithErrorHandler(_ handler: @escaping (Error) -> Void) -> Any { service }
    func invalidate() { service.cancelAll() }
    #else
    private let connection: NSXPCConnection
    private init(_ connection: NSXPCConnection) { self.connection = connection }
    var remoteObjectProxy: Any { connection.remoteObjectProxy }
    func remoteObjectProxyWithErrorHandler(_ handler: @escaping (Error) -> Void) -> Any {
        connection.remoteObjectProxyWithErrorHandler(handler)
    }
    func invalidate() { connection.invalidate() }
    static func connect(from bundle: Bundle) -> MapResourceConnection? {
        let serviceURL = bundle.bundleURL.appendingPathComponent("Contents/XPCServices/FITMapResources.xpc")
        guard let service = Bundle(url: serviceURL), let identifier = service.bundleIdentifier,
              let requirement = MapResourceSigning.requirement(for: serviceURL) else { return nil }
        let connection = NSXPCConnection(serviceName: identifier)
        connection.remoteObjectInterface = NSXPCInterface(with: MapResourceProtocol.self)
        connection.setCodeSigningRequirement(requirement)
        connection.resume()
        return MapResourceConnection(connection)
    }
    #endif
}
