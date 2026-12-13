import Foundation

enum MapboxRequest {
    static let sample = URL(string: "https://api.mapbox.com/v4/mapbox.satellite/1/0/0@2x.jpg90")!

    static func publicToken(_ input: String) -> String? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.utf8.count <= 4096,
              text.range(of: #"^pk\.[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil else { return nil }
        return text
    }

    static func isSatellite(_ url: URL) -> Bool {
        MapResourcePolicy.allows(url) && url.host?.hasSuffix(".mapbox.com") == true
    }

    static func authorize(_ url: URL, token: String) -> URL? {
        guard isSatellite(url), let token = publicToken(token),
              var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        var items = parts.queryItems?.filter { $0.name == "secure" } ?? []
        items.append(URLQueryItem(name: "access_token", value: token))
        parts.queryItems = items
        return parts.url
    }

    // TileJSON can echo the credential in every tile template. Only pass public map metadata to WebKit.
    static func publicMetadata(_ data: Data) -> Data? {
        guard let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let templates = fields["tiles"] as? [String], !templates.isEmpty else { return nil }
        var result = fields.filter { ["tilejson", "minzoom", "maxzoom", "bounds", "scheme", "attribution"].contains($0.key) }
        result["tiles"] = templates.map { String($0.prefix { $0 != "?" && $0 != "#" }) }
        guard let bytes = try? JSONSerialization.data(withJSONObject: result),
              let text = String(data: bytes, encoding: .utf8),
              !text.contains("access_token"), !text.contains("pk.") else { return nil }
        return bytes
    }
}
