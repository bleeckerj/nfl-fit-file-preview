import Foundation

enum GPXPreviewError: LocalizedError {
    case unreadable, malformed, tooLarge

    var errorDescription: String? {
        switch self {
        case .unreadable: return "This GPX file could not be read."
        case .malformed: return "This file is incomplete or is not a valid GPX document."
        case .tooLarge: return "This GPX file is too large to preview. The limit is 100 MB."
        }
    }
}

enum GPXRouteDecoder {
    static let maximumFileSize = 100 * 1024 * 1024

    static func decode(url: URL, includesProfile: Bool = true) throws -> RouteSummary {
        try Task.checkCancellation()
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let data: Data
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= maximumFileSize else { throw GPXPreviewError.tooLarge }
            data = try Data(contentsOf: url)
        } catch let error as GPXPreviewError {
            throw error
        } catch {
            throw GPXPreviewError.unreadable
        }
        return try decode(data: data, filename: url.lastPathComponent, includesProfile: includesProfile)
    }

    static func decode(data: Data, filename: String, includesProfile: Bool = true) throws -> RouteSummary {
        try Task.checkCancellation()
        guard data.count <= maximumFileSize else { throw GPXPreviewError.tooLarge }
        let parser = XMLParser(data: data)
        let listener = GPXRouteListener(includesProfile: includesProfile)
        parser.shouldProcessNamespaces = true
        parser.shouldResolveExternalEntities = false
        parser.externalEntityResolvingPolicy = .never
        parser.delegate = listener
        let parsed = parser.parse()
        try Task.checkCancellation()
        guard parsed, listener.validRoot, !listener.rejected else { throw GPXPreviewError.malformed }
        return listener.summary(filename: filename)
    }
}

private final class GPXRouteListener: NSObject, XMLParserDelegate {
    private var path: [String] = []
    private var elementNames: [String] = []
    private var elementNamespaces: [String] = []
    private var namespace = ""
    private var tracks = GPXSegmentAccumulator()
    private var routes = GPXSegmentAccumulator()
    private var metadataDate: Date?
    private var coordinate: RouteCoordinate?
    private var pointDate: Date?
    private var fieldText = ""
    private var fieldKey: String?
    private var fieldDepth = 0
    private var altitude: Double?
    private var heartRate: Double?
    private var cadence: Double?
    private var temperature: Double?
    private var power: Double?
    private var extensionPower: Double?
    private var documentName: String?
    private var documentDescription: String?
    private var creator: String?
    private var containerName: String?
    private var containerDescription: String?
    private var containerType: String?
    private var containerPointCount = 0
    private let dates = ISO8601DateFormatter()
    private let fractionalDates: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private(set) var validRoot = false
    private(set) var rejected = false

    init(includesProfile: Bool) {
        tracks.includesProfile = includesProfile
        routes.includesProfile = includesProfile
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String]) {
        guard !Task.isCancelled else { parser.abortParsing(); return }
        guard path.count < 64 else { reject(parser); return }
        if path.isEmpty {
            namespace = namespaceURI ?? ""
            validRoot = name == "gpx" && ["", "http://www.topografix.com/GPX/1/0",
                                         "http://www.topografix.com/GPX/1/1"].contains(namespace)
            guard validRoot else { reject(parser); return }
            creator = MetadataText.clean(attributes["creator"])
        }
        path.append((namespaceURI ?? "") == namespace ? name : "")
        elementNames.append(name)
        elementNamespaces.append(namespaceURI ?? "")
        if path == ["gpx", "trk"] || path == ["gpx", "rte"] {
            containerName = nil
            containerDescription = nil
            containerType = nil
            containerPointCount = isTrackContainer ? tracks.pointCount : routes.pointCount
        }
        if isTrackPoint || isRoutePoint {
            coordinate = nil
            pointDate = nil
            altitude = nil
            heartRate = nil
            cadence = nil
            temperature = nil
            power = nil
            extensionPower = nil
            if let latitude = attributes["lat"].flatMap(Double.init),
               let longitude = attributes["lon"].flatMap(Double.init) {
                coordinate = RouteCoordinate(latitude: latitude, longitude: longitude)
            }
        }
        fieldKey = currentFieldKey
        fieldDepth = path.count
        fieldText = ""
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard !Task.isCancelled else { parser.abortParsing(); return }
        if let fieldKey {
            let limit = ["time", "metadataTime", "ele", "hr", "cad", "atemp", "power", "extensionPower"].contains(fieldKey) ? 256 : 16_384
            guard fieldText.utf8.count + string.utf8.count <= limit else { reject(parser); return }
            fieldText += string
        }
    }

    func parser(_ parser: XMLParser, foundCDATA data: Data) {
        guard let text = String(data: data, encoding: .utf8) else { reject(parser); return }
        self.parser(parser, foundCharacters: text)
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        guard !Task.isCancelled else { parser.abortParsing(); return }
        if let fieldKey, fieldDepth == path.count {
            accept(fieldKey, text: fieldText.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        fieldKey = nil
        if isTrackPoint {
            tracks.append(coordinate, date: pointDate, altitude: altitude,
                          heartRate: heartRate, cadence: cadence, temperature: temperature, power: power ?? extensionPower)
        }
        if isRoutePoint {
            routes.append(coordinate, date: pointDate, altitude: altitude,
                          heartRate: heartRate, cadence: cadence, temperature: temperature, power: power ?? extensionPower)
        }
        if path == ["gpx", "trk"], tracks.pointCount > containerPointCount {
            if let containerName { tracks.names.append(containerName) }
            if let containerDescription { tracks.descriptions.append(containerDescription) }
            if let containerType { tracks.activityTypes.append(containerType) }
        }
        if path == ["gpx", "rte"], routes.pointCount > containerPointCount {
            if let containerName { routes.names.append(containerName) }
            if let containerDescription { routes.descriptions.append(containerDescription) }
            if let containerType { routes.activityTypes.append(containerType) }
        }
        if path == ["gpx", "trk", "trkseg"] { tracks.split() }
        if path == ["gpx", "rte"] { routes.split() }
        path.removeLast()
        elementNames.removeLast()
        elementNamespaces.removeLast()
    }

    // Refuse internal entities; the parser's .never policy suppresses external entity loading.
    func parser(_ parser: XMLParser, foundInternalEntityDeclarationWithName name: String, value: String?) {
        reject(parser)
    }

    func parser(_ parser: XMLParser, foundExternalEntityDeclarationWithName name: String,
                publicID: String?, systemID: String?) {
        reject(parser)
    }

    private var isTrackPoint: Bool { path == ["gpx", "trk", "trkseg", "trkpt"] }
    private var isRoutePoint: Bool { path == ["gpx", "rte", "rtept"] }
    private var isTrackContainer: Bool { path == ["gpx", "trk"] }

    private var currentFieldKey: String? {
        let parent = Array(path.dropLast())
        let leaf = path.last ?? ""
        if parent == ["gpx", "trk", "trkseg", "trkpt"] || parent == ["gpx", "rte", "rtept"] {
            return ["ele", "time"].contains(leaf) ? leaf : nil
        }
        if parent == ["gpx", "metadata"] || parent == ["gpx"] {
            if leaf == "time" { return "metadataTime" }
            if leaf == "name" { return "documentName" }
            if leaf == "desc" { return "documentDescription" }
        }
        if parent == ["gpx", "trk"] || parent == ["gpx", "rte"] {
            if leaf == "name" { return "containerName" }
            if leaf == "desc" { return "containerDescription" }
            if leaf == "type" { return "containerType" }
        }
        if leaf == "power", parent == ["gpx", "trk", "trkseg", "trkpt", "extensions"]
            || parent == ["gpx", "rte", "rtept", "extensions"] { return "power" }
        let extensionParent = Array(path.dropLast(2))
        if extensionParent == ["gpx", "trk", "trkseg", "trkpt", "extensions"]
            || extensionParent == ["gpx", "rte", "rtept", "extensions"] {
            let uri = elementNamespaces.last ?? ""
            if ["http://www.garmin.com/xmlschemas/TrackPointExtension/v1",
                "http://www.garmin.com/xmlschemas/TrackPointExtension/v2"].contains(uri),
               elementNamespaces.dropLast().last == uri,
               elementNames.dropLast().last == "TrackPointExtension",
               let sensor = elementNames.last, ["hr", "cad", "atemp", "power"].contains(sensor) {
                return sensor == "power" ? "extensionPower" : sensor
            }
        }
        return nil
    }

    private func accept(_ key: String, text: String) {
        switch key {
        case "time": pointDate = fractionalDates.date(from: text) ?? dates.date(from: text)
        case "metadataTime": metadataDate = fractionalDates.date(from: text) ?? dates.date(from: text)
        case "ele": altitude = Double(text).flatMap { $0.isFinite ? $0 : nil }
        case "hr": heartRate = Double(text).flatMap { $0 > 0 && $0 < 255 && $0.rounded() == $0 ? $0 : nil }
        case "cad": cadence = Double(text).flatMap { $0 >= 0 && $0 < 255 && $0.rounded() == $0 ? $0 : nil }
        case "atemp": temperature = Double(text).flatMap { $0.isFinite ? $0 : nil }
        case "power": power = power ?? RouteMetric(Double(text))?.value
        case "extensionPower": extensionPower = extensionPower ?? RouteMetric(Double(text))?.value
        case "documentName": documentName = MetadataText.clean(text)
        case "documentDescription": documentDescription = MetadataText.clean(text)
        case "containerName": containerName = MetadataText.clean(text)
        case "containerDescription": containerDescription = MetadataText.clean(text)
        case "containerType": containerType = MetadataText.clean(text)
        default: break
        }
    }

    private func reject(_ parser: XMLParser) {
        rejected = true
        parser.abortParsing()
    }

    func summary(filename: String) -> RouteSummary {
        // Exports can contain a planned route alongside the actual track; display the track once.
        var selected = tracks.pointCount > 0 ? tracks : routes
        selected.split()
        let metadata = RouteMetadata(name: selected.names.first ?? documentName,
            names: MetadataText.unique(selected.names),
            descriptions: MetadataText.unique(selected.descriptions + [documentDescription].compactMap { $0 }),
            activityTypes: MetadataText.unique(selected.activityTypes), source: creator,
            elevation: selected.finishElevation(), sensors: selected.sensors.statistics)
        return RouteSummary(filename: filename, segments: selected.segments,
                            date: selected.firstDate ?? metadataDate,
                            distanceMeters: selected.pointCount > 1 ? selected.distance : nil,
                            durationSeconds: selected.duration,
                            durationIsElapsed: true, distanceIsEstimated: true, metadata: metadata,
                            profile: selected.profile.samples)
    }
}
