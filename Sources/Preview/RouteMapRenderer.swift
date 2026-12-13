import AppKit

protocol RouteMapRenderer: NSView {
    func display(_ summary: RouteSummary)
    func fitRoute()
    func reset()
    func setCursor(_ coordinate: RouteCoordinate?)
}

enum RouteMapStyle: Int, CaseIterable {
    case apple, relief, blackbird, satellite
    var title: String { ["Apple Maps", "Relief", "Blackbird", "Satellite"][rawValue] }
    var identifier: String { ["apple", "relief", "blackbird", "satellite"][rawValue] }
    var requiresToken: Bool { self == .blackbird || self == .satellite }
}

@MainActor
struct MapLibreResources {
    let bundle: Bundle
    let credentials: MapboxStore
    init(bundle: Bundle = Bundle(for: MapLibreRouteMapView.self), credentials: MapboxStore? = nil) {
        self.credentials = credentials ?? .shared
        let plugin = bundle.builtInPlugInsURL?.appendingPathComponent("FITQuickLook.appex")
        self.bundle = plugin.flatMap(Bundle.init(url:)) ?? bundle
    }
    var html: String? {
        guard let url = bundle.url(forResource: "MapLibre", withExtension: "html") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }
    func supports(_ style: RouteMapStyle) -> Bool {
        style == .apple || (bundle.url(forResource: "MapLibre", withExtension: "html") != nil
                             && (!style.requiresToken || credentials.status.enabled))
    }
}
