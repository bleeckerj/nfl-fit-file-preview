import Foundation
import UniformTypeIdentifiers
import XCTest

final class QuickLookTypeTests: XCTestCase {
    func testBuiltExtensionSupportsSystemPreferredFITAndGPXTypes() throws {
        let products = Bundle(for: Self.self).bundleURL.deletingLastPathComponent()
        let app = products.appendingPathComponent("FIT Preview.app")
        let path = app.appendingPathComponent("Contents/PlugIns/FITQuickLook.appex/Contents/Info.plist")
        let plist = try XCTUnwrap(try PropertyListSerialization.propertyList(from: Data(contentsOf: path), format: nil) as? [String: Any])
        let configuration = try XCTUnwrap(plist["NSExtension"] as? [String: Any])
        let attributes = try XCTUnwrap(configuration["NSExtensionAttributes"] as? [String: Any])
        let identifiers = try XCTUnwrap(attributes["QLSupportedContentTypes"] as? [String])
        let supported = identifiers.compactMap { UTType($0) }
        for suffix in ["fit", "FIT", "gpx", "GPX"] {
            let actual = try XCTUnwrap(UTType(filenameExtension: suffix))
            XCTAssertTrue(supported.contains { actual.conforms(to: $0) },
                          "The installed system prefers \(actual.identifier) for .\(suffix), which this extension does not support")
        }
    }
}
