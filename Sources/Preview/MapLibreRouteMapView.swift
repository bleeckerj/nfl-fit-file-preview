import AppKit
import WebKit
import OSLog

final class MapLibreRouteMapView: NSView, RouteMapRenderer, WKNavigationDelegate {
    private var web: WKWebView?
    private var relay: MapStatusRelay?
    private var resourceBridge: MapResourceBridge?
    private let resources: MapLibreResources
    private let suppliedConfiguration: WKWebViewConfiguration?
    private let rendersTerrain: Bool
    private var generation = 0
    private var ready = false
    private var summary: RouteSummary?
    private var cursor: RouteCoordinate?
    var orbitPoint: RouteCoordinate?
    var showsPlaceNames = true
    private var loadTimeout: DispatchWorkItem?
    private var failureMessage: String?
    private var loggedFailures = 0
    private let logger = Logger(subsystem: "com.nearfuturelaboratory.fitpreview", category: "MapImagery")
    var style: RouteMapStyle = .blackbird
    var trace = RouteTrace() {
        didSet { if trace != oldValue { updateTrace() } }
    }
    private var stroke: [String: Any] { trace.stroke(for: style, terrain: rendersTerrain).webValue }

    private func updateTrace() {
        guard ready, summary != nil else { return }
        web?.callAsyncJavaScript("(terrain ? window.routeTerrain : window.routeMap).trace(stroke, generation)",
            arguments: ["terrain": rendersTerrain, "stroke": stroke, "generation": generation],
            in: nil, in: .page, completionHandler: nil)
    }
    var pitch = 0
    var reliefHeight = 1.0 {
        didSet {
            guard style == .relief, !rendersTerrain, oldValue != reliefHeight else { return }
            updateCamera("height", value: reliefHeight)
        }
    }
    var terrainHeight = 1.5
    var terrainBackground = TerrainBackground.clouds {
        didSet {
            guard rendersTerrain, ready, terrainBackground != oldValue else { return }
            web?.callAsyncJavaScript("window.routeTerrain.background(value, generation)",
                arguments: ["value": terrainBackground.rawValue, "generation": generation],
                in: nil, in: .page, completionHandler: nil)
        }
    }
    var terrainActive = true {
        didSet {
            guard rendersTerrain, ready, terrainActive != oldValue else { return }
            web?.callAsyncJavaScript("window.routeTerrain.setActive(active)", arguments: ["active": terrainActive],
                                     in: nil, in: .page, completionHandler: nil)
        }
    }
    var onStatus: ((String) -> Void)?
    var onState: ((String) -> Void)?
    var onPitchChange: ((Int) -> Void)?
    // Allows a network-free worker/geometry test without a provider credential.
    var allowsUnconfiguredMap = false

    init(resources: MapLibreResources? = nil, configuration: WKWebViewConfiguration? = nil,
         rendersTerrain: Bool = false) {
        self.resources = resources ?? MapLibreResources()
        self.suppliedConfiguration = configuration
        self.rendersTerrain = rendersTerrain
        super.init(frame: .zero)
        if rendersTerrain { style = .relief }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func display(_ summary: RouteSummary) {
        self.summary = summary
        generation += 1
        failureMessage = nil
        loggedFailures = 0
        guard (rendersTerrain ? resources.supports(.relief) : resources.supports(style)) || allowsUnconfiguredMap else {
            onStatus?("Open FIT Preview → Settings… to verify your Mapbox token.")
            return
        }
        onStatus?(rendersTerrain ? "Loading terrain…" : "Loading map…")
        if web == nil { loadWebView() }
        if ready { sendRoute() }
        startTimeout()
    }

    private func loadWebView() {
        guard let html = resources.html else {
            onStatus?("Map resources are unavailable. Select Apple Maps to continue."); return
        }
        let configuration = suppliedConfiguration ?? WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let relay = MapStatusRelay(owner: self)
        self.relay = relay
        configuration.userContentController.add(relay, name: "mapStatus")
        let bridge = MapResourceBridge(bundle: Bundle(for: MapLibreRouteMapView.self), credentials: resources.credentials)
        resourceBridge = bridge
        if let bridge { configuration.userContentController.add(bridge, name: "mapResource") }
        let web = WKWebView(frame: bounds, configuration: configuration)
        bridge?.attach(to: web)
        web.navigationDelegate = self
        web.setAccessibilityLabel(rendersTerrain ? "Route terrain model" : "Recorded route map")
        if rendersTerrain {
            web.addGestureRecognizer(NSMagnificationGestureRecognizer(target: self, action: #selector(magnifyTerrain(_:))))
        }
        web.translatesAutoresizingMaskIntoConstraints = false
        addSubview(web)
        NSLayoutConstraint.activate([
            web.leadingAnchor.constraint(equalTo: leadingAnchor), web.trailingAnchor.constraint(equalTo: trailingAnchor),
            web.topAnchor.constraint(equalTo: topAnchor), web.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        self.web = web
        web.loadHTMLString(html, baseURL: URL(string: "https://fit-preview.invalid/"))
    }

    private func sendRoute() {
        guard let summary, let payload = MapLibreRoutePayload(summary, includingPlacemarks: !rendersTerrain) else { return }
        let route = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(payload))) ?? [:]
        let imagery = style.requiresToken && !allowsUnconfiguredMap && resources.credentials.status.enabled
        if rendersTerrain {
            web?.callAsyncJavaScript("""
                window.routeTerrain.display(route, height, style, imagery, generation, stroke, background, active, labels);
                window.routeTerrain.cursor(cursor, generation);
                """, arguments: ["route": route, "height": terrainHeight, "style": style.identifier,
                                 "background": terrainBackground.rawValue, "active": terrainActive, "stroke": stroke,
                                 "imagery": imagery, "labels": showsPlaceNames,
                                 "cursor": coordinateArgument(cursor), "generation": generation],
                in: nil, in: .page) { [weak self, generation] result in
                    if case .failure = result, self?.generation == generation { self?.showFailure() }
                }
            return
        }
        let script = """
            window.routeMap.display(route, style, pitch, imagery, generation, stroke, reliefHeight);
            window.routeMap.cursor(cursor, generation);
            window.routeMap.placeNames(labels);
            window.routeMap.orbit(orbit);
            """
        web?.callAsyncJavaScript(script,
            arguments: ["route": route, "stroke": stroke, "reliefHeight": reliefHeight,
                        "style": style.identifier, "pitch": pitch, "imagery": imagery,
                        "cursor": coordinateArgument(cursor), "orbit": coordinateArgument(orbitPoint),
                        "labels": showsPlaceNames, "generation": generation], in: nil, in: .page) { [weak self, generation] result in
            guard let self, self.generation == generation else { return }
            if case .failure = result { self.showFailure() }
        }
    }

    func diagnostics(_ completion: @escaping (Any?, Error?) -> Void) {
        guard let web else { completion(nil, nil); return }
        if rendersTerrain {
            web.evaluateJavaScript("window.routeTerrain?.diagnostics()", completionHandler: completion)
        } else {
            web.evaluateJavaScript("({ api: typeof window.routeMap, map: window.routeMap?.diagnostics() })", completionHandler: completion)
        }
    }

    func fitRoute() {
        if rendersTerrain {
            web?.evaluateJavaScript("window.routeTerrain?.resetView()", completionHandler: nil)
            return
        }
        pitch = 0
        orbitPoint = nil
        web?.evaluateJavaScript("window.routeMap?.fit()", completionHandler: nil)
    }

    private func coordinateArgument(_ coordinate: RouteCoordinate?) -> Any {
        coordinate.map { [$0.longitude, $0.latitude] } as Any? ?? NSNull()
    }

    func setCursor(_ coordinate: RouteCoordinate?) {
        guard coordinate != cursor else { return }
        cursor = coordinate
        guard ready else { return }
        let script = rendersTerrain ? "window.routeTerrain.cursor(point, generation)" : "window.routeMap.cursor(point, generation)"
        web?.callAsyncJavaScript(script,
                                arguments: ["point": coordinateArgument(coordinate), "generation": generation],
                                in: nil, in: .page, completionHandler: nil)
    }

    func setOrbit(_ coordinate: RouteCoordinate?) {
        orbitPoint = coordinate
        updateCamera("orbit", value: coordinateArgument(coordinate))
    }

    func setPlaceNames(_ visible: Bool) {
        showsPlaceNames = visible
        updateCamera("placeNames", value: visible)
    }

    func rotate(_ degrees: Int) {
        if rendersTerrain {
            web?.callAsyncJavaScript("window.routeTerrain.rotate(value)", arguments: ["value": degrees],
                                     in: nil, in: .page, completionHandler: nil)
        } else { updateCamera("rotate", value: degrees) }
    }

    func capture(size: CGSize) async throws -> NSImage {
        guard let web, ready else { throw FrameError.loading }
        let request = generation
        let script = "return await (terrain ? window.routeTerrain : window.routeMap).capture(w,h,id)"
        let result = try? await web.callAsyncJavaScript(script,
            arguments: ["w": Int(size.width), "h": Int(size.height), "terrain": rendersTerrain, "id": request],
            in: nil, contentWorld: .page)
        guard request == generation, self.web === web else { throw FrameError.changed }
        guard let encoded = result as? String, let bytes = Data(base64Encoded: encoded),
              let image = NSImage(data: bytes) else { throw FrameError.loading }
        return image
    }

    func setTerrainHeight(_ height: Double) {
        terrainHeight = height
        guard ready else { return }
        web?.callAsyncJavaScript("window.routeTerrain.height(value)", arguments: ["value": height],
                                in: nil, in: .page, completionHandler: nil)
    }

    func setTerrainSurface(_ style: RouteMapStyle) {
        self.style = style
        guard rendersTerrain, ready else { return }
        updateTrace()
        let imagery = style.requiresToken && resources.credentials.status.enabled
        web?.callAsyncJavaScript("window.routeTerrain.surface(style, imagery, generation)",
                                 arguments: ["style": style.identifier, "imagery": imagery, "generation": generation],
                                 in: nil, in: .page, completionHandler: nil)
    }

    @objc private func magnifyTerrain(_ gesture: NSMagnificationGestureRecognizer) {
        let value = gesture.magnification
        gesture.magnification = 0
        guard ready, value != 0 else { return }
        web?.callAsyncJavaScript("window.routeTerrain.zoom(value)", arguments: ["value": value],
                                in: nil, in: .page, completionHandler: nil)
    }

    private func updateCamera(_ name: String, value: Any) {
        guard ready else { return }
        web?.callAsyncJavaScript("(terrain ? window.routeTerrain : window.routeMap)[name](value)",
                                arguments: ["terrain": rendersTerrain, "name": name, "value": value],
                                in: nil, in: .page, completionHandler: nil)
    }
    func setPitch(_ value: Int) {
        pitch = value
        guard ready else { return }
        web?.callAsyncJavaScript("window.routeMap.tilt(pitch)", arguments: ["pitch": value],
                                in: nil, in: .page, completionHandler: nil)
    }

    func reset() {
        generation += 1
        summary = nil; ready = false; cursor = nil; orbitPoint = nil
        loadTimeout?.cancel(); loadTimeout = nil
        web?.configuration.userContentController.removeScriptMessageHandler(forName: "mapStatus")
        web?.configuration.userContentController.removeScriptMessageHandler(forName: "mapResource")
        resourceBridge?.invalidate(); resourceBridge = nil
        web?.stopLoading()
        web?.navigationDelegate = nil
        web?.removeFromSuperview()
        web = nil; relay = nil
    }

    fileprivate func receive(_ message: WKScriptMessage) {
        guard message.webView === web, message.frameInfo.isMainFrame, let body = message.body as? [String: Any],
              let state = body["state"] as? String else { return }
        if state == "ready" {
            guard !ready else { return }
            ready = true; sendRoute(); onState?(state); return
        }
        guard body["generation"] as? Int == generation else { return }
        if state == "tilt", let pitch = body["pitch"] as? Int {
            self.pitch = pitch
            onPitchChange?(pitch)
            onState?(state)
            return
        }
        if state == "rendered" { loadTimeout?.cancel(); failureMessage = nil; onStatus?("") }
        if state == "unavailable" {
            loadTimeout?.cancel()
            if let failure = body["failure"] as? [String: Any] {
                if let status = failure["status"] as? Int,
                   failure["source"] as? String == "satellite" || (failure["host"] as? String)?.hasSuffix("mapbox.com") == true {
                    failureMessage = (100...599).contains(status) ? "Mapbox satellite imagery returned HTTP \(status)." : "Mapbox satellite imagery could not connect."
                } else if (failure["reason"] as? String)?.hasPrefix("csp:") == true {
                    failureMessage = "A map resource was blocked by the preview’s loading policy."
                }
            }
            showFailure()
        }
        onState?(state)
    }

    private func startTimeout() {
        loadTimeout?.cancel()
        let request = generation
        let timeout = DispatchWorkItem { [weak self] in
            guard let self, self.generation == request else { return }
            self.showFailure()
        }
        loadTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 20, execute: timeout)
    }
    private func showFailure() {
        if rendersTerrain {
            onStatus?("Terrain is unavailable. Select Map to return to the route overview.")
            return
        }
        onStatus?("\(failureMessage ?? "Map imagery is unavailable.") Recorded stats remain available. Select Apple Maps to try another basemap.")
        guard loggedFailures < 3 else { return }
        loggedFailures += 1
        diagnostics { [weak self] value, _ in
            guard let self, let value, JSONSerialization.isValidJSONObject(value),
                  let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]),
                  let json = String(data: data, encoding: .utf8) else { return }
            self.logger.error("Map imagery diagnostics: \(json, privacy: .public)")
        }
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        reset(); showFailure()
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { showFailure() }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { showFailure() }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url,
           url.scheme == "https", let host = url.host,
           ["www.mapbox.com", "mapbox.com", "www.openstreetmap.org", "openstreetmap.org",
            "openfreemap.org", "mapterhorn.com", "www.maxar.com"].contains(host) {
            NSWorkspace.shared.open(url)
        }
        // Keep the embedded document local; only explicit provider-link clicks open externally.
        decisionHandler(["about:blank", "https://fit-preview.invalid/"].contains(navigationAction.request.url?.absoluteString ?? "") && navigationAction.navigationType == .other ? .allow : .cancel)
    }
    deinit {
        loadTimeout?.cancel()
        web?.configuration.userContentController.removeScriptMessageHandler(forName: "mapStatus")
        web?.configuration.userContentController.removeScriptMessageHandler(forName: "mapResource")
        web?.stopLoading()
    }
}

private final class MapStatusRelay: NSObject, WKScriptMessageHandler {
    weak var owner: MapLibreRouteMapView?
    init(owner: MapLibreRouteMapView) { self.owner = owner }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        owner?.receive(message)
    }
}
