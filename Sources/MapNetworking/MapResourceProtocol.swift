import Foundation

@objc(FITMapResourceProtocol)
protocol MapResourceProtocol {
    func fetch(_ address: String, requestID: String, reply: @escaping (Data?, Int, Int) -> Void)
    func cancel(_ requestID: String)
    func snapshot(_ request: Data, requestID: String, reply: @escaping (Data?) -> Void)
    func cancelSnapshot(_ requestID: String)
}

final class MapResourceConnection {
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
