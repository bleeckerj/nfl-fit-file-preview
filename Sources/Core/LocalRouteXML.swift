import Foundation

struct RouteXMLElement {
    let name: String
    let namespace: String
}

enum RouteXMLFileError: LocalizedError {
    case unreadable(String), malformed(String), tooLarge(String), empty(String)

    var errorDescription: String? {
        switch self {
        case let .unreadable(format): "This \(format) file could not be read."
        case let .malformed(format): "This file is incomplete or is not a valid \(format) document."
        case let .tooLarge(format): "This \(format) file is too large to preview."
        case let .empty(format): "No supported route or activity was found in this \(format) file."
        }
    }
}

final class LocalRouteXML: NSObject, XMLParserDelegate {
    typealias Start = ([RouteXMLElement], [String: String]) -> Int?
    typealias End = ([RouteXMLElement], String?) -> Void
    static let maximumBytes = 100 * 1024 * 1024

    private let start: Start
    private let end: End
    private var path: [RouteXMLElement] = []
    private var limit: Int?
    private var bytes = 0
    private var text = ""
    private var failed = false

    init(start: @escaping Start, end: @escaping End) {
        self.start = start
        self.end = end
    }

    static func read(_ url: URL, format: String) throws -> Data {
        try Task.checkCancellation()
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= maximumBytes else { throw RouteXMLFileError.tooLarge(format) }
            return try Data(contentsOf: url, options: .mappedIfSafe)
        } catch let error as RouteXMLFileError { throw error }
        catch { throw RouteXMLFileError.unreadable(format) }
    }

    func parse(_ data: Data, format: String, allowIndentedDeclaration: Bool = false) throws {
        try Task.checkCancellation()
        guard data.count <= Self.maximumBytes else { throw RouteXMLFileError.tooLarge(format) }
        let parser = XMLParser(data: allowIndentedDeclaration ? Self.unindentDeclaration(data) : data)
        parser.shouldProcessNamespaces = true
        parser.shouldResolveExternalEntities = false
        parser.externalEntityResolvingPolicy = .never
        parser.delegate = self
        let valid = parser.parse()
        try Task.checkCancellation()
        guard valid, !failed else { throw RouteXMLFileError.malformed(format) }
    }

    // Some TCX exports indent the XML declaration. Preserve the encoding and all document content.
    private static func unindentDeclaration(_ data: Data) -> Data {
        let hasBOM = data.starts(with: [0xEF, 0xBB, 0xBF])
        let contents = data.dropFirst(hasBOM ? 3 : 0)
        let trimmed = contents.drop(while: isXMLWhitespace)
        guard trimmed.startIndex != contents.startIndex, trimmed.starts(with: "<?xml".utf8),
              let next = trimmed.dropFirst(5).first, isXMLWhitespace(next) else { return data }
        guard hasBOM else { return trimmed }
        var result = data
        result.removeSubrange(contents.startIndex..<trimmed.startIndex)
        return result
    }

    private static func isXMLWhitespace(_ byte: UInt8) -> Bool {
        byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String]) {
        guard !Task.isCancelled, path.count < 64 else { reject(parser); return }
        path.append(RouteXMLElement(name: name, namespace: namespaceURI ?? ""))
        limit = start(path, attributes)
        text = ""; bytes = 0
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard !Task.isCancelled else { reject(parser); return }
        guard let limit else { return }
        bytes += string.utf8.count
        guard bytes <= limit else { reject(parser); return }
        text += string
    }

    func parser(_ parser: XMLParser, foundCDATA data: Data) {
        guard let string = String(data: data, encoding: .utf8) else { reject(parser); return }
        self.parser(parser, foundCharacters: string)
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        guard !Task.isCancelled, !path.isEmpty else { reject(parser); return }
        end(path, limit.map { _ in text.trimmingCharacters(in: .whitespacesAndNewlines) })
        limit = nil
        text = ""
        path.removeLast()
    }

    func parser(_ parser: XMLParser, foundInternalEntityDeclarationWithName name: String, value: String?) {
        reject(parser)
    }

    func parser(_ parser: XMLParser, foundExternalEntityDeclarationWithName name: String,
                publicID: String?, systemID: String?) { reject(parser) }

    private func reject(_ parser: XMLParser) {
        failed = true
        parser.abortParsing()
    }
}
