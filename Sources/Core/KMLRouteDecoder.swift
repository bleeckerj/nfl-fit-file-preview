import Foundation

enum KMLRouteDecoder {
    static func decode(url: URL) throws -> RouteSummary {
        try decode(data: LocalRouteXML.read(url, format: "KML"), filename: url.lastPathComponent)
    }

    static func decode(data: Data, filename: String) throws -> RouteSummary {
        let reader = KMLReader()
        try LocalRouteXML(start: reader.start, end: reader.end).parse(data, format: "KML")
        guard reader.validRoot else { throw RouteXMLFileError.malformed("KML") }
        return try reader.summary(filename: filename)
    }
}

private final class KMLReader {
    private var namespace = ""
    private var documentName: String?
    private var placemarkName: String?
    private var placemarkPoints: [RouteCoordinate] = []
    private var placemarks: [RoutePlacemark] = []
    private var geometry = RouteSegmentBuilder()
    private var distance = 0.0
    private(set) var validRoot = false

    func start(_ path: [RouteXMLElement], attributes: [String: String]) -> Int? {
        if path.count == 1, let root = path.first {
            namespace = root.namespace
            validRoot = root.name == "kml" && ["", "http://www.opengis.net/kml/2.2",
                "http://earth.google.com/kml/2.1", "http://earth.google.com/kml/2.0"].contains(namespace)
        }
        guard let names = names(path) else { return nil }
        if names == ["kml", "Document", "name"] { return 16_384 }
        guard let contents = contents(of: names) else { return nil }
        if contents.isEmpty { placemarkName = nil; placemarkPoints.removeAll(keepingCapacity: true) }
        if contents == ["name"] { return 16_384 }
        return geometryKind(in: contents) == nil ? nil : 16 * 1024 * 1024
    }

    func end(_ path: [RouteXMLElement], text: String?) {
        guard let names = names(path) else { return }
        if names == ["kml", "Document", "name"] { documentName = documentName ?? MetadataText.clean(text); return }
        guard let contents = contents(of: names) else { return }
        if contents.isEmpty {
            if let placemarkName {
                placemarks += placemarkPoints.map { RoutePlacemark(name: placemarkName, coordinate: $0) }
            }
            return
        }
        if contents == ["name"] { placemarkName = placemarkName ?? MetadataText.clean(text); return }
        guard let text, let kind = geometryKind(in: contents) else { return }
        let tokens = text.split(whereSeparator: \.isWhitespace)
        if kind == "Point" {
            if tokens.count == 1, let point = tokens.first.flatMap(coordinate) { placemarkPoints.append(point) }
            return
        }
        var previous: RouteCoordinate?
        for token in tokens {
            guard !Task.isCancelled else { return }
            let point = coordinate(token)
            if let previous, let point { distance += RouteDistance.meters(from: previous, to: point) }
            geometry.append(point)
            previous = point
        }
        geometry.split()
    }

    func summary(filename: String) throws -> RouteSummary {
        let segments = geometry.finish().filter { $0.count > 1 }
        guard !segments.isEmpty || !placemarks.isEmpty else { throw RouteXMLFileError.empty("KML") }
        return RouteSummary(filename: filename, segments: segments, date: nil,
            distanceMeters: distance > 0 ? distance : nil, durationSeconds: nil, durationIsElapsed: false,
            distanceIsEstimated: true, metadata: RouteMetadata(name: documentName), placemarks: placemarks)
    }

    private func names(_ path: [RouteXMLElement]) -> [String]? {
        guard validRoot, path.allSatisfy({ $0.namespace == namespace }) else { return nil }
        return path.map(\.name)
    }

    private func contents(of path: [String]) -> ArraySlice<String>? {
        guard let index = path.firstIndex(of: "Placemark"),
              path[1..<index].allSatisfy({ $0 == "Document" || $0 == "Folder" }) else { return nil }
        return path[(index + 1)...]
    }

    private func geometryKind(in path: ArraySlice<String>) -> String? {
        let suffix = path.drop(while: { $0 == "MultiGeometry" })
        guard suffix.count == 2, suffix.last == "coordinates",
              let kind = suffix.first, ["LineString", "Point"].contains(kind) else { return nil }
        return kind
    }

    private func coordinate(_ text: Substring) -> RouteCoordinate? {
        let fields = text.split(separator: ",", omittingEmptySubsequences: false)
        guard (2...3).contains(fields.count), let longitude = Double(fields[0]), let latitude = Double(fields[1]) else { return nil }
        return RouteCoordinate(latitude: latitude, longitude: longitude)
    }
}
