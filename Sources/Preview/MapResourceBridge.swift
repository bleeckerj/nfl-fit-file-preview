import Foundation
import WebKit
import OSLog

final class MapResourceBridge: NSObject, WKScriptMessageHandler {
    private weak var web: WKWebView?
    private let connection: MapResourceConnection
    private var pending = Set<String>()
    private var loggedConnectionFailure = false

    init?(bundle: Bundle) {
        guard let connection = MapResourceConnection.connect(from: bundle) else { return nil }
        self.connection = connection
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
        proxy?.fetch(address, requestID: id) { [weak self] data, status, code in
            DispatchQueue.main.async { self?.finish(id, data: data, status: status, code: code) }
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
