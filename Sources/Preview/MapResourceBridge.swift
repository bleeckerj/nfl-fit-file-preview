import Foundation
import WebKit
import OSLog

@MainActor
final class MapResourceBridge: NSObject, WKScriptMessageHandler {
    private weak var web: WKWebView?
    private let connection: MapResourceConnection
    private let credentials: MapboxStore
    private var pending = Set<String>()
    private var loggedConnectionFailure = false

    init?(bundle: Bundle, credentials: MapboxStore) {
        guard let connection = MapResourceConnection.connect(from: bundle) else { return nil }
        self.connection = connection
        self.credentials = credentials
        super.init()
    }

    func attach(to web: WKWebView) { self.web = web }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.webView === web, message.frameInfo.isMainFrame,
              let body = message.body as? [String: Any], let id = body["id"] as? String,
              UUID(uuidString: id) != nil else { return }
        if body["cancel"] as? Bool == true {
            pending.remove(id)
            (connection.remoteObjectProxy as? MapResourceProtocol)?.cancel(id)
            return
        }
        guard pending.count < MapResourcePolicy.maximumRequests, !pending.contains(id),
              let address = body["url"] as? String, let url = URL(string: address), MapResourcePolicy.allows(url) else {
            respond(id, data: nil, status: 0, code: NSURLErrorUnsupportedURL)
            return
        }
        let satellite = MapboxRequest.isSatellite(url)
        let metadata = satellite && url.path.hasSuffix(".json")
        let request: URL
        let credentialID = credentials.credentialID
        if satellite {
            guard let token = credentials.activeToken, let authorized = MapboxRequest.authorize(url, token: token) else {
                respond(id, data: nil, status: 401, code: NSURLErrorUserAuthenticationRequired)
                return
            }
            request = authorized
        } else { request = url }
        pending.insert(id)
        let proxy = connection.remoteObjectProxyWithErrorHandler { [weak self] error in
            DispatchQueue.main.async {
                guard let self, self.pending.contains(id) else { return }
                if !self.loggedConnectionFailure {
                    self.loggedConnectionFailure = true
                    Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "MapResources").error("Map helper connection failed with code \((error as NSError).code, privacy: .public)")
                }
                self.finish(id, data: nil, status: 0, code: NSURLErrorCannotConnectToHost)
            }
        } as? MapResourceProtocol
        proxy?.fetch(request.absoluteString, requestID: id) { [weak self] data, status, code in
            let payload = metadata ? data.flatMap(MapboxRequest.publicMetadata) : data
            DispatchQueue.main.async {
                guard let self, self.pending.contains(id) else { return }
                self.finish(id, data: payload, status: status, code: code)
                if satellite, let credentialID, credentialID == self.credentials.credentialID {
                    if status == 401 || status == 403 || status == 429 {
                        self.credentials.report(.response(data: nil, status: status, code: code), for: credentialID)
                    } else if status == 200, !metadata, payload != nil, self.credentials.status.enabled,
                              self.credentials.status.check != .verified {
                        self.credentials.report(.verified, for: credentialID)
                    }
                }
            }
        }
    }

    private func finish(_ id: String, data: Data?, status: Int, code: Int) {
        guard pending.remove(id) != nil else { return }
        respond(id, data: data, status: status, code: code)
    }

    private func respond(_ id: String, data: Data?, status: Int, code: Int) {
        web?.callAsyncJavaScript("window.mapResources?.receive(id, payload, status, code)",
            arguments: ["id": id, "payload": data?.base64EncodedString() as Any? ?? NSNull(), "status": status, "code": code],
            in: nil, in: .page, completionHandler: nil)
    }

    func invalidate() {
        pending.removeAll()
        connection.invalidate()
        web = nil
    }

    deinit { connection.invalidate() }
}
