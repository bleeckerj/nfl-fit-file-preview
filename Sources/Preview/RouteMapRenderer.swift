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

struct MapLibreResources {
    let bundle: Bundle
    init(bundle: Bundle = Bundle(for: MapLibreRouteMapView.self)) {
        let plugin = bundle.builtInPlugInsURL?.appendingPathComponent("FITQuickLook.appex")
        self.bundle = plugin.flatMap(Bundle.init(url:)) ?? bundle
    }
    var html: String? {
        guard let url = bundle.url(forResource: "MapLibre", withExtension: "html") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }
    var token: String? {
        guard let url = bundle.url(forResource: "MapLibreConfiguration", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: String],
              let token = object["publicToken"], token.hasPrefix("pk."),
              token.range(of: "^pk\\.[A-Za-z0-9._-]+$", options: .regularExpression) != nil else { return nil }
        return token
    }
    func supports(_ style: RouteMapStyle) -> Bool {
        style == .apple || (bundle.url(forResource: "MapLibre", withExtension: "html") != nil
                             && (!style.requiresToken || token != nil))
    }
}
