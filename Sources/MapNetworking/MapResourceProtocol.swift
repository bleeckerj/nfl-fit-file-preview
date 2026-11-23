import Foundation

@objc(FITMapResourceProtocol)
protocol MapResourceProtocol {
    func fetch(_ address: String, requestID: String, reply: @escaping (Data?, Int, Int) -> Void)
    func cancel(_ requestID: String)
    func snapshot(_ request: Data, requestID: String, reply: @escaping (Data?) -> Void)
    func cancelSnapshot(_ requestID: String)
}

enum MapResourceConnection {
    static func connect(from bundle: Bundle) -> NSXPCConnection? {
        let serviceURL = bundle.bundleURL.appendingPathComponent("Contents/XPCServices/FITMapResources.xpc")
        guard let service = Bundle(url: serviceURL), let identifier = service.bundleIdentifier,
              let requirement = MapResourceSigning.requirement(for: serviceURL) else { return nil }
        let connection = NSXPCConnection(serviceName: identifier)
        connection.remoteObjectInterface = NSXPCInterface(with: MapResourceProtocol.self)
        connection.setCodeSigningRequirement(requirement)
        connection.resume()
        return connection
    }
}
